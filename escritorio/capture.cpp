// SPDX-License-Identifier: GPL-3.0-or-later
#include "capture.h"
#include <LayerShellQt/Window>
#include <QFile>
#include <QFontDatabase>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QKeyEvent>
#include <QProcess>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQmlPropertyMap>
#include <QQuickImageProvider>
#include <QQuickItem>
#include <QQuickView>
#include <QScreen>
#include <algorithm>
#include <memory>
#include <mutex>
#include <unistd.h>
#include <vector>

namespace {
class Still final : public QQuickImageProvider {
    QImage frame;
    std::mutex mutex;
    QString lastId;
    QImage lastImage;

  public:
    explicit Still(QImage image) : QQuickImageProvider(Image), frame(std::move(image)) {}
    QImage selected(const QString& id) {
        std::lock_guard lock(mutex);
        return id == lastId ? lastImage : QImage{};
    }
    QImage requestImage(const QString& name, QSize* size, const QSize&) override {
        QImage image = frame;
        if (name.startsWith("window/")) {
            // QML requests this preview asynchronously. Save exactly the frame
            // shown, even when another application overlaps the selected one.
            const QString id = name.mid(7);
            image = selected(id);
            if (image.isNull()) {
                QProcess shot;
                shot.start("grim", {"-T", id, "-t", "ppm", "-"});
                if (!shot.waitForFinished(1800) || shot.exitCode() != 0)
                    return {};
                image = QImage::fromData(shot.readAllStandardOutput(), "PPM");
                std::lock_guard lock(mutex);
                lastImage = image;
                lastId = id;
            }
        }
        if (size)
            *size = image.size();
        return image;
    }
};

struct Output {
    QScreen* screen;
    QJsonObject info;
    QImage frame;
    std::unique_ptr<QQuickView> view;
    Still* still = nullptr; // owned by view.engine()
};

class Capture final : public QObject {
    Q_OBJECT
#if QT_VERSION >= QT_VERSION_CHECK(6, 11, 0)
    std::unique_ptr<QQmlPropertyMap> state{QQmlPropertyMap::create()};
#else
    std::unique_ptr<QQmlPropertyMap> state{std::make_unique<QQmlPropertyMap>()};
#endif
    QQmlPropertyMap& action = *state;
    std::vector<Output> displays;
    bool done = false;
    bool sending = false;
    QJsonObject result;
    QImage image;

  public:
    bool open(const QJsonObject& input) {
        auto options = input["options"].toObject();
        for (auto it = options.begin(); it != options.end(); ++it)
            action.insert(it.key(), it.value().toVariant());
        const auto screens = QGuiApplication::screens();
        // Request the displays in parallel. No overlay is mapped until all frames
        // are frozen. Unselected pixels never go into a file or the clipboard.
        std::vector<std::unique_ptr<QProcess>> shots;
        for (auto source : input["outputs"].toArray()) {
            auto info = source.toObject();
            for (auto* screen : screens) {
                if (info["name"].toString() != screen->name())
                    continue;
                auto process = std::make_unique<QProcess>();
                process->start("grim", {"-o", screen->name(), "-s",
                                        QString::number(info["scale"].toDouble(1)), "-t", "ppm", "-"});
                shots.emplace_back(std::move(process));
                displays.push_back({screen, info, {}, {}});
            }
        }
        if (displays.empty())
            return false;
        if (std::none_of(displays.begin(), displays.end(), [this](const auto& display) {
                return display.screen->name() == action.value("monitor").toString();
            }))
            action.insert("monitor", displays.front().screen->name());

        for (size_t i = 0; i < shots.size(); i++) {
            auto& process = *shots[i];
            if (!process.waitForFinished(4000) || process.exitCode() != 0)
                return false;
            auto& output = displays[i];
            output.frame = QImage::fromData(process.readAllStandardOutput(), "PPM");
            if (output.frame.isNull())
                return false;
        }
        auto fontId = QFontDatabase::addApplicationFont(":/assets/dvg_orbitron.ttf");
        for (auto& output : displays) {
            output.view = std::make_unique<QQuickView>();
            auto& view = *output.view;
            auto* screen = output.screen;
            view.setScreen(screen);
            view.setFlags(Qt::Window | Qt::FramelessWindowHint);
            view.setColor(Qt::transparent);
            view.setResizeMode(QQuickView::SizeRootObjectToView);
            using Layer = LayerShellQt::Window;
            auto* l = Layer::get(&view);
            if (!l)
                return false;
            l->setScope("dvg-captura");
            l->setScreen(screen);
            l->setAnchors(Layer::Anchors(Layer::AnchorTop) | Layer::AnchorBottom | Layer::AnchorLeft |
                          Layer::AnchorRight);
            l->setLayer(Layer::LayerOverlay);
            l->setDesiredSize(QSize(0, 0));
            l->setExclusiveZone(-1);
            l->setKeyboardInteractivity(Layer::KeyboardInteractivityExclusive);
            l->setActivateOnShow(true);
            l->setCloseOnDismissed(true);
            view.resize(screen->size());
            output.still = new Still(output.frame);
            view.engine()->addImageProvider("still", output.still);
            auto* ctx = view.rootContext();
            ctx->setContextProperty("session", this);
            ctx->setContextProperty("actionState", &action);
            ctx->setContextProperty("displayInfo", output.info.toVariantMap());
            ctx->setContextProperty("frameSize", output.frame.size());
            ctx->setContextProperty("techFont",
                                    QFontDatabase::applicationFontFamilies(fontId).value(0, "Fira Sans"));
            view.setSource(QUrl("qrc:/qml/Capture.qml"));
            if (view.status() != QQuickView::Ready)
                return false;
            view.installEventFilter(this);
            connect(screen, &QScreen::geometryChanged, this, &Capture::cancel);
        }
        connect(qGuiApp, &QGuiApplication::screenRemoved, this, &Capture::cancel);
        connect(qGuiApp, &QGuiApplication::screenAdded, this, &Capture::cancel);
        for (auto& d : displays)
            d.view->show();
        return true;
    }

    bool eventFilter(QObject* obj, QEvent* ev) override {
        if (ev->type() == QEvent::Close)
            cancel();
        if (ev->type() != QEvent::KeyPress || sending || done)
            return false;
        if (static_cast<QKeyEvent*>(ev)->key() == Qt::Key_Escape) {
            cancel();
            return true;
        }
        // A compositor can assign the keyboard to the last mapped output.
        for (auto& d : displays) {
            if (d.view.get() == obj || d.screen->name() != action.value("monitor").toString())
                continue;
            sending = true;
            QCoreApplication::sendEvent(d.view.get(), ev);
            sending = false;
            return true;
        }
        return false;
    }
    Q_INVOKABLE void cancel() {
        if (done)
            return;
        done = true;
        QCoreApplication::quit();
    }
    Q_INVOKABLE void commit(const QString& monitor, const QRectF& logical, int windowIndex) {
        if (done || logical.isEmpty() || monitor != action.value("monitor").toString())
            return;
        for (auto& d : displays) {
            if (d.screen->name() != monitor)
                continue;
            QSize size = d.view->size();
            const auto box = logical.toRect().intersected(QRect(QPoint(), size));
            if (box.isEmpty())
                return;
            const auto x = [&](int v) { return qRound(double(v) * d.frame.width() / size.width()); };
            const auto y = [&](int v) { return qRound(double(v) * d.frame.height() / size.height()); };
            const bool video = action.value("video").toBool();
            result = {{"monitor", monitor},
                      {"video", video},
                      {"edit", action.value("edit").toBool()},
                      {"audio", action.value("audio").toString()},
                      {"mode", action.value("mode").toString()},
                      {"window", windowIndex},
                      {"rect", QJsonArray{box.x(), box.y(), box.width(), box.height()}}};
            if (!video) {
                if (action.value("mode").toString() == "window") {
                    const auto windows = d.info["windows"].toArray();
                    const auto id = windows.at(windowIndex).toObject()["id"].toString();
                    image = d.still->selected(id);
                } else {
                    image = d.frame.copy(x(box.x()), y(box.y()), x(box.x() + box.width()) - x(box.x()),
                                         y(box.y() + box.height()) - y(box.y()));
                }
                if (image.isNull()) {
                    result = {};
                    return;
                }
            }
            done = true;
            for (auto& view : displays)
                view.view->hide();
            QCoreApplication::quit();
            return;
        }
    }
    int send() {
        if (result.isEmpty())
            return 0;
        QFile out;
        if (!out.open(stdout, QIODevice::WriteOnly))
            return 4;
        auto line = QJsonDocument(result).toJson(QJsonDocument::Compact) + '\n';
        if (out.write(line) != line.size())
            return 4;
        if (!image.isNull() && !image.save(&out, "PNG"))
            return 4;
        return out.flush() ? 0 : 4;
    }
};
} // namespace
int runCapture(QGuiApplication& app) {
    if (isatty(fileno(stdin))) {
        qWarning("Ejecuta xiuhcoatl screenshot para abrir el selector.");
        return 2;
    }
    if (!QGuiApplication::platformName().startsWith("wayland"))
        return 2;
    QFile source;
    if (!source.open(stdin, QIODevice::ReadOnly))
        return 2;
    const QJsonObject input = QJsonDocument::fromJson(source.readAll()).object();
    QQuickWindow::setDefaultAlphaBuffer(true);
    Capture selector;
    if (!selector.open(input))
        return 3;
    int status = app.exec();
    return status ? status : selector.send();
}
#include "capture.moc"
