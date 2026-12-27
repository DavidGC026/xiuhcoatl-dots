// SPDX-License-Identifier: GPL-3.0-or-later
#include "catalog.h"
#include "capture.h"
#include "home.h"
#include "plasma.h"
#include <LayerShellQt/Window>
#include <QCommandLineParser>
#include <QCryptographicHash>
#include <QDir>
#include <QFontDatabase>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QKeyEvent>
#include <QLocalServer>
#include <QLocalSocket>
#include <QLockFile>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickView>
#include <QRegularExpression>
#include <QScreen>
#include <QStandardPaths>
#include <QSurfaceFormat>
#include <QTextStream>
#include <QThread>
#include <QTimer>
#include <vector>

namespace {
class Toggle {
    std::unique_ptr<QLockFile> lock;
    QLocalServer server;

  public:
    // A second invocation on the same Wayland socket asks the first one to close.
    int acquire(bool closeOnly) {
        auto dir = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
        if (dir.isEmpty())
            return -1;
        auto display = QCryptographicHash::hash(qgetenv("WAYLAND_DISPLAY"), QCryptographicHash::Sha256)
                           .toHex()
                           .left(12);
        auto path = dir + "/dvg-orbita-" + display;
        auto notify = [&]() {
            QLocalSocket s;
            s.connectToServer(path);
            if (!s.waitForConnected(100))
                return false;
            s.disconnectFromServer();
            return true;
        };
        if (notify())
            return 0;
        if (closeOnly)
            return 0;
        lock = std::make_unique<QLockFile>(path + ".lock");
        if (!lock->tryLock(0)) {
            for (int retry = 0; retry < 12; retry++) {
                QThread::msleep(15);
                if (notify())
                    return 0;
                if (lock->tryLock(0))
                    break;
            }
            if (!lock->isLocked())
                return -1;
        }
        QLocalServer::removeServer(path);
        server.setSocketOptions(QLocalServer::UserAccessOption);
        if (!server.listen(path))
            return -1;
        QObject::connect(&server, &QLocalServer::newConnection, qApp, []() { QCoreApplication::quit(); });
        return 1;
    }
};
class ReleaseFilter final : public QObject {
    bool pressed = false, warming = true;
    // Keep only events addressed to our layer while the search field receives focus.
    // Deliver them in order, then discard this in-memory startup queue.
    std::vector<std::unique_ptr<QKeyEvent>> firstKeys;

  public:
    using QObject::QObject;
    void ready(QQuickView* view) {
        if (!warming || !view->isActive() || !view->activeFocusItem() ||
            (view->activeFocusItem()->objectName() != "search" &&
             view->activeFocusItem()->objectName() != "settingsPanel"))
            return;
        warming = false;
        for (auto& ev : firstKeys)
            QCoreApplication::sendEvent(view, ev.get());
        firstKeys.clear();
    }
    bool eventFilter(QObject*, QEvent* ev) override {
        if (ev->type() == QEvent::KeyPress || ev->type() == QEvent::KeyRelease) {
            auto* k = static_cast<QKeyEvent*>(ev);
            if (warming) {
                if (k->key() == Qt::Key_Escape) {
                    QCoreApplication::quit();
                    return true;
                }
                if (firstKeys.size() < 96)
                    firstKeys.emplace_back(k->clone());
                return true;
            }
            if (k->isAutoRepeat())
                return false;
            bool meta =
                k->key() == Qt::Key_Meta || k->key() == Qt::Key_Super_L || k->key() == Qt::Key_Super_R;
            if (ev->type() == QEvent::KeyPress) {
                pressed = meta &&
                          !(k->modifiers() & (Qt::ShiftModifier | Qt::AltModifier | Qt::ControlModifier));
            } else if (meta && pressed) {
                pressed = false;
                // Exclusive layers can receive the key instead of the compositor.
                // Give the normal toggle an opportunity to win on other compositors.
                QTimer::singleShot(105, qApp, &QCoreApplication::quit);
                return true;
            }
        } else if (ev->type() == QEvent::MouseButtonPress || ev->type() == QEvent::Wheel ||
                   ev->type() == QEvent::FocusOut)
            pressed = false;
        return false;
    }
};
} // namespace

int main(int argc, char** argv) {
    QCoreApplication::setApplicationName("dvg-orbita");
    QCoreApplication::setApplicationVersion("2.0.1");
    if (argc >= 2 && QString::fromLocal8Bit(argv[1]) == "--grabar-ventana") {
        QCoreApplication core(argc, argv);
        return recordWindow(core.arguments().mid(2));
    }
    if (argc == 2) {
        const auto op = QString::fromLocal8Bit(argv[1]);
        if (op == "--inicio" || op == "--estado-inicio" || op == "--detener-inicio") {
            QCoreApplication core(argc, argv);
            return runSupervisor(core, op);
        }
    }
    QGuiApplication::setDesktopFileName("dvg-orbita");
    QGuiApplication app(argc, argv);
    app.setApplicationDisplayName("Xiuhcóatl · Órbita");
    QCommandLineParser p;
    p.setApplicationDescription("Cajón de aplicaciones DVG para Hyprland");
    p.addHelpOption();
    p.addVersionOption();
    p.addOptions(
        {{"preview", "Abre una ventana de prueba sin lanzar aplicaciones ni guardar cambios."},
         {"capture", "Guarda únicamente esta vista de prueba en un PNG y termina.", "imagen.png"},
         {"size", "Tamaño de la ventana de prueba.", "anchoXalto", "1920x1200"},
         {"static", "Inicia sin animación de plasma."},
         {"query", "Consulta inicial.", "texto"},
         {"tab", "Categoría inicial, de 0 a 5.", "índice", "0"},
         {"page", "Página inicial en la vista de prueba.", "número", "1"},
         {"panel", "Abre directamente las opciones de Personalizar."},
         {"inicio", "Inicia el supervisor de escritorio de esta sesión."},
         {"estado-inicio", "Indica si Inicio está visible, cubierto o en espera."},
         {"detener-inicio", "Descarga la capa de Inicio de esta sesión."},
         {"captura", "Selector interno de xiuhcoatl screenshot. Lee JSON desde la entrada estándar."},
         {"home-layer", "Crea los widgets sin interceptar el teclado.", "pantalla"},
         {"home-preview", "Vista de Inicio en una ventana sin ejecutar aplicaciones."},
         {"fondo", "Imagen local para la prueba de Inicio.", "ruta"},
         {"close", "Cierra el menú de esta sesión si está abierto."},
         {"check", "Comprueba las entradas y cuenta los iconos disponibles."},
         {"list", "Imprime los resultados locales en formato JSON, sin abrir aplicaciones."}});
    p.process(app);
    if (p.isSet("captura"))
        return runCapture(app);
    bool preview = p.isSet("preview") || p.isSet("capture");
    bool diagnostic = p.isSet("list") || p.isSet("check");
    bool gpu = !p.isSet("static") && qgetenv("QT_QUICK_BACKEND") != "software" &&
               qgetenv("QSG_RHI_BACKEND") != "software" && QGuiApplication::platformName() != "offscreen";
    if (p.isSet("home-layer") || p.isSet("home-preview"))
        return runDesktop(app, p, gpu);
    Toggle instance;
    if (!preview && !diagnostic) {
        if (!QGuiApplication::platformName().startsWith("wayland")) {
            qWarning("Órbita necesita una sesión Wayland. Prueba --preview.");
            return 2;
        }
        const int result = instance.acquire(p.isSet("close"));
        if (result <= 0) {
            if (result < 0)
                qWarning("No se pudo reservar el socket de Órbita.");
            return result != 0;
        }
    }
    const int tab = qBound(0, p.value("tab").toInt(), 5);
    if (diagnostic) {
        Catalog catalog(preview, gpu);
        QJsonDocument json;
        if (p.isSet("list"))
            json = QJsonDocument(QJsonArray::fromVariantList(catalog.matches(tab, p.value("query"))));
        else {
            QJsonArray counts;
            for (int i = 0; i <= 5; ++i)
                counts.append(int(catalog.matches(i, {}).size()));
            json = QJsonDocument(QJsonObject{{"aplicaciones", catalog.count()},
                                             {"dvg", catalog.customCount()},
                                             {"pestanas", counts},
                                             {"inicio", int(catalog.homeApps().size())},
                                             {"favoritas", int(catalog.favorites().size())},
                                             {"esfera", catalog.target()["name"].toString()}});
        }
        QTextStream(stdout) << json.toJson(QJsonDocument::Compact) << '\n';
        return 0;
    }
    if (gpu)
        QQuickWindow::setGraphicsApi(QSGRendererInterface::OpenGL);
    else
        QQuickWindow::setGraphicsApi(QSGRendererInterface::Software);
    std::unique_ptr<Catalog> data;
    qmlRegisterType<Plasma>("Dvg.Orbita", 1, 0, "Plasma");
    QQuickView view;
    view.setColor(QColor("#09080d"));
    view.setResizeMode(QQuickView::SizeRootObjectToView);
    QObject::connect(view.engine(), &QQmlEngine::quit, &app, &QCoreApplication::quit);
    QObject::connect(&view, &QQuickWindow::sceneGraphError, &app, [](auto, const QString& msg) {
        qWarning() << msg;
        QCoreApplication::exit(5);
    });
    ReleaseFilter filter;
    if (!preview) {
        using Layer = LayerShellQt::Window;
        view.setFlags(Qt::FramelessWindowHint | Qt::Window);
        auto layer = Layer::get(&view);
        if (!layer) {
            qWarning("No se pudo crear la capa de Órbita.");
            return 3;
        }
        layer->setScope("dvg-orbita");
        layer->setAnchors(Layer::Anchors(Layer::AnchorTop) | Layer::AnchorBottom | Layer::AnchorLeft |
                          Layer::AnchorRight);
        layer->setLayer(Layer::LayerOverlay);
        layer->setDesiredSize(QSize(0, 0));
        layer->setExclusiveZone(-1);
        layer->setWantsToBeOnActiveScreen(true);
        layer->setKeyboardInteractivity(Layer::KeyboardInteractivityExclusive);
        layer->setActivateOnShow(true);
        layer->setCloseOnDismissed(true);
        view.installEventFilter(&filter);
        view.resize(app.primaryScreen()->geometry().size());
    } else {
        auto match = QRegularExpression("^(\\d+)[xX](\\d+)$").match(p.value("size"));
        if (!match.hasMatch())
            return 2;
        view.resize(qBound(320, match.captured(1).toInt(), 7680),
                    qBound(360, match.captured(2).toInt(), 4320));
    }
    // The minimal layer gets the keyboard before the inventory and the grid are built.
    auto populate = [&] {
        data = std::make_unique<Catalog>(preview, gpu);
        auto& catalog = *data;
        QFontDatabase::addApplicationFont(":/assets/dvg_orbitron.ttf");
        view.engine()->addImageProvider("desktop", new SystemIcons(&catalog));
        view.rootContext()->setContextProperty("deck", &catalog);
        view.rootContext()->setContextProperty(
            "boot", QVariantMap{{"width", view.width()},
                                {"height", view.height()},
                                {"query", p.value("query")},
                                {"tab", tab},
                                {"panel", p.isSet("panel")},
                                {"page", preview ? qMax(0, p.value("page").toInt() - 1) : 0}});
        QObject::connect(&catalog, &Catalog::activated, &app, &QCoreApplication::quit);
        view.setSource(QUrl("qrc:/qml/Main.qml"));
        if (view.status() != QQuickView::Ready) {
            QTimer::singleShot(0, &app, [&app] { app.exit(3); });
            return;
        }
        if (!preview) {
            QObject::connect(&view, &QQuickWindow::activeFocusItemChanged, &filter,
                             [&] { filter.ready(&view); });
            QObject::connect(&view, &QWindow::activeChanged, &filter, [&] { filter.ready(&view); });
            filter.ready(&view);
        }
    };
    if (preview)
        populate();
    else {
        view.setSource(QUrl("qrc:/qml/Prelude.qml"));
        if (view.status() != QQuickView::Ready)
            return 3;
        QObject::connect(
            &view, &QQuickWindow::frameSwapped, &view, populate,
            static_cast<Qt::ConnectionType>(Qt::QueuedConnection | Qt::SingleShotConnection));
    }
    view.show();
    if (p.isSet("capture")) {
        QTimer::singleShot(690, &view, [&]() {
            auto image = view.grabWindow();
            bool ok = !image.isNull() && image.save(p.value("capture"), "PNG");
            if (!ok)
                qWarning("Falló la captura.");
            app.exit(ok ? 0 : 4);
        });
    }
    return app.exec();
}
