// SPDX-License-Identifier: GPL-3.0-or-later
#include "home.h"
#include "catalog.h"
#include "plasma.h"
#include "music.h"
#include <LayerShellQt/Window>
#include <QCommandLineParser>
#include <QDir>
#include <QFileInfo>
#include <QFileSystemWatcher>
#include <QFontDatabase>
#include <QGuiApplication>
#include <QLockFile>
#include <QProcess>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickView>
#include <QRegularExpression>
#include <QScreen>
#include <QStandardPaths>
#include <QSocketNotifier>
#include <unistd.h>

DesktopActions::DesktopActions(QQuickView* v, bool test) : view(v), preview(test) {
    // Only the supervisor owns this pipe. Pausing never unmaps the desktop.
    if (!preview && qEnvironmentVariableIsSet("XIUH_DESKTOP_PIPE")) {
        auto* input = new QSocketNotifier(STDIN_FILENO, QSocketNotifier::Read, this);
        connect(input, &QSocketNotifier::activated, this, [this, input]() {
            char flags[64];
            const auto n = ::read(STDIN_FILENO, flags, sizeof(flags));
            if (n <= 0) {
                input->setEnabled(false);
                return;
            }
            bool shown = flags[n - 1] == '1';
            if (shown != m_exposed) {
                m_exposed = shown;
                Q_EMIT exposureChanged();
            }
        });
    }
}
void DesktopActions::regions(const QVariantList& items) {
    if (preview)
        return;
    QRegion mask;
    for (const auto& r : items)
        mask |= r.toRectF().toAlignedRect();
    if (mask.isEmpty())
        return;
    if (view->mask() != mask)
        view->setMask(mask);
}
void DesktopActions::open(const QStringList& args) {
    if (preview) {
        Q_EMIT previewNotice(args.isEmpty() ? "Aplicaciones" : "Personalizar");
        return;
    }
    if (!QProcess::startDetached(QCoreApplication::applicationFilePath(), args))
        Q_EMIT previewNotice("No se pudo abrir Órbita.");
}
void DesktopActions::openDrawer(bool settings) {
    open(settings ? QStringList{"--panel"} : QStringList{});
}

int runDesktop(QGuiApplication& app, const QCommandLineParser& p, bool gpu) {
    const bool preview = p.isSet("home-preview") || p.isSet("capture");
    if (!preview && !QGuiApplication::platformName().startsWith("wayland"))
        return 2;
    QLockFile singleton(QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation) + "/dvg-home-" +
                        QString::number(qHash(qgetenv("WAYLAND_DISPLAY"), 0), 16) + ".lock");
    if (!preview && !singleton.tryLock(300))
        return 0;
    QScreen* screen = app.primaryScreen();
    if (!preview) {
        for (QScreen* s : app.screens())
            if (s->name() == p.value("home-layer"))
                screen = s;
        if (!screen || screen->name() != p.value("home-layer"))
            return 2;
    }
    QQuickWindow::setGraphicsApi(gpu ? QSGRendererInterface::OpenGL : QSGRendererInterface::Software);
    QQuickWindow::setDefaultAlphaBuffer(true);
    QFontDatabase::addApplicationFont(":/assets/dvg_orbitron.ttf");
    qmlRegisterType<Plasma>("Dvg.Orbita", 1, 0, "Plasma");
    qmlRegisterType<MusicLink>("Dvg.Orbita", 1, 0, "MusicLink");
    qmlRegisterType<MusicDial>("Dvg.Orbita", 1, 0, "MusicDial");
    Catalog catalog(preview, gpu);
    QQuickView view;
    DesktopActions home(&view, preview);
    view.setColor(Qt::transparent);
    view.setResizeMode(QQuickView::SizeRootObjectToView);
    view.engine()->addImageProvider("desktop", new SystemIcons(&catalog));
    view.rootContext()->setContextProperty("deck", &catalog);
    view.rootContext()->setContextProperty("desk", &home);
    view.rootContext()->setContextProperty(
        "wallpaper", preview && p.isSet("fondo")
                         ? QUrl::fromLocalFile(QFileInfo(p.value("fondo")).absoluteFilePath())
                         : QUrl());
    QObject::connect(view.engine(), &QQmlEngine::quit, &app, &QCoreApplication::quit);
    QFileSystemWatcher preferences;
    QTimer debounce;
    if (!preview) {
        view.setScreen(screen);
        view.setFlags(Qt::Window | Qt::FramelessWindowHint | Qt::WindowDoesNotAcceptFocus);
        using L = LayerShellQt::Window;
        auto* l = L::get(&view);
        if (!l)
            return 3;
        l->setScope("dvg-inicio");
        l->setScreen(screen);
        l->setAnchors(L::Anchors(L::AnchorBottom) | L::AnchorLeft | L::AnchorRight);
        l->setLayer(L::LayerBottom);
        l->setExclusiveZone(-1);
        l->setKeyboardInteractivity(L::KeyboardInteractivityNone);
        l->setActivateOnShow(false);
        l->setCloseOnDismissed(true);
        auto resize = [l, screen, &view]() {
            auto sz = screen->geometry().size();
            int h = qRound(sz.height() * .50);
            l->setDesiredSize(QSize(0, h));
            view.resize(sz.width(), h);
        };
        resize();
        QObject::connect(screen, &QScreen::geometryChanged, &view, resize);
        QObject::connect(&app, &QGuiApplication::screenRemoved, &view, [&app, screen](QScreen* other) {
            if (other == screen)
                app.quit();
        });
        auto config = QFileInfo(catalog.preferencesFile()).absolutePath();
        if (QDir().mkpath(config))
            preferences.addPath(config);
        debounce.setSingleShot(true);
        debounce.setInterval(80);
        QObject::connect(&preferences, &QFileSystemWatcher::directoryChanged, &catalog,
                         [&] { debounce.start(); });
        QObject::connect(&debounce, &QTimer::timeout, &catalog, &Catalog::syncPreferences);
    } else {
        auto m = QRegularExpression("^(\\d+)[xX](\\d+)$").match(p.value("size"));
        if (!m.hasMatch())
            return 2;
        view.resize(qBound(320, m.captured(1).toInt(), 7680), qBound(360, m.captured(2).toInt(), 4320));
    }
    view.setSource(QUrl("qrc:/qml/Inicio.qml"));
    if (view.status() != QQuickView::Ready)
        return 3;
    view.show();
    if (p.isSet("capture")) {
        QTimer::singleShot(690, &view, [&] {
            auto frame = view.grabWindow();
            app.exit(!frame.isNull() && frame.save(p.value("capture"), "PNG") ? 0 : 4);
        });
    }
    return app.exec();
}
