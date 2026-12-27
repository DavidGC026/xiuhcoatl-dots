// SPDX-License-Identifier: GPL-3.0-or-later
#include "catalog.h"
#include "plasma.h"
#include <QDir>
#include <QFontDatabase>
#include <QGuiApplication>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickView>
#include <QTemporaryDir>
#include <QtTest/QSignalSpy>
#include <QtTest/QTest>

static QQuickItem* itemByName(QQuickItem* root, const QString& name) {
    if (root->objectName() == name)
        return root;
    for (auto i : root->childItems()) {
        if (auto match = itemByName(i, name))
            return match;
    }
    return nullptr;
}
static void writeFile(const QString& path, const QByteArray& data) {
    QFile f(path);
    if (!f.open(QFile::WriteOnly) || f.write(data) != data.size())
        qFatal("No se preparó el entorno de pruebas");
}

class Checks : public QObject {
    Q_OBJECT
  private:
    Catalog* model = nullptr;
    QQuickView* view = nullptr;
    QQuickItem* root = nullptr;
    QQuickItem* lookup(const QString& name) { return itemByName(root, name); }
    QPoint center(QQuickItem* item) { return item->mapToScene(item->boundingRect().center()).toPoint(); }
    void click(const QString& name, Qt::MouseButton button = Qt::LeftButton) {
        auto* item = lookup(name);
        QVERIFY2(item, qPrintable(name));
        QVERIFY(item->isVisible());
        // A new Repeater has all its delegates before Row/Grid lays them out.
        // Resolve their coordinates before synthesizing the mouse click.
        if (auto* parent = item->parentItem())
            parent->ensurePolished();
        QTest::mouseClick(view, button, Qt::NoModifier, center(item));
        QCoreApplication::processEvents();
    }
    void type(QString text) {
        for (auto c : text.toUpper())
            QTest::keyClick(view, static_cast<Qt::Key>(c.unicode()));
    }
    void key(Qt::Key k, Qt::KeyboardModifiers m = Qt::NoModifier) {
        QTest::keyClick(view, k, m);
        QCoreApplication::processEvents();
    }
  private Q_SLOTS:
    void initTestCase() {
        QFontDatabase::addApplicationFont(":/assets/dvg_orbitron.ttf");
        qmlRegisterType<Plasma>("Dvg.Orbita", 1, 0, "Plasma");
        auto dir = QDir::homePath() + "/share/applications";
        QVERIFY(QDir().mkpath(dir));
        auto insert = [&](QString id, QString name, QString extra = "") {
            auto file = "[Desktop Entry]\nType=Application\nName=" + name +
                        "\nExec=/usr/bin/true\nIcon=application-x-executable\n" + extra + "\n";
            writeFile(dir + "/" + id + ".desktop", file.toUtf8());
        };
        insert("kitty", "kitty");
        insert("com.dvguzman.tanatl", "Tanatl");
        insert("com.dvg.browser", "Temoa");
        insert("dvg-software", "DVG Tools");
        insert("waydroid.com.dvguzman.jarvis", "Jarvis");
        insert("waydroid.com.brave.browser", "Brave");
        insert("brave-browser", "Brave");
        insert("ignored", "Oculta", "NoDisplay=true");
        insert("system-test", "Aplicación inédita", "Categories=Office;");
        for (int i = 0; i < 53; ++i)
            insert("testing-" + QString::number(i), "Test " + QString::number(i));
    }
    void init() {
        model = new Catalog(true, false);
        view = new QQuickView;
        view->setResizeMode(QQuickView::SizeRootObjectToView);
        view->resize(1600, 1000);
        view->engine()->addImageProvider("desktop", new SystemIcons(model));
        view->rootContext()->setContextProperty("deck", model);
        view->rootContext()->setContextProperty("boot", QVariantMap{{"query", ""},
                                                                    {"tab", 0},
                                                                    {"page", 0},
                                                                    {"panel", false},
                                                                    {"width", 1600},
                                                                    {"height", 1000}});
        view->setSource(QUrl("qrc:/qml/Main.qml"));
        QVERIFY(view->status() == QQuickView::Ready);
        view->show();
        QVERIFY(QTest::qWaitForWindowExposed(view));
        root = view->rootObject();
        QTRY_VERIFY(lookup("search")->hasActiveFocus());
    }
    void cleanup() {
        delete view;
        delete model;
        root = nullptr;
    }
    void batteryGauge() {
        QQuickView glyph;
        glyph.setSource(QUrl("qrc:/qml/Glyph.qml"));
        QCOMPARE(glyph.status(), QQuickView::Ready);
        glyph.show();
        QVERIFY(QTest::qWaitForWindowExposed(&glyph));
        auto* icon = glyph.rootObject();
        auto* fill = itemByName(icon, "batteryFill");
        QVERIFY(fill);
        icon->setProperty("name", "battery");
        icon->setProperty("batteryLevel", 100);
        const auto full = fill->width();
        QVERIFY(full > 0);
        icon->setProperty("batteryLevel", 37);
        QCOMPARE(fill->width(), full * 0.37);
        icon->setProperty("name", "battery-charging");
        QCOMPARE(fill->width(), full * 0.37);
        icon->setProperty("batteryLevel", 120);
        QCOMPARE(fill->width(), full);
        icon->setProperty("batteryLevel", 1);
        QVERIFY(fill->width() > 0);
        icon->setProperty("batteryLevel", 0);
        QVERIFY(!fill->isVisible());
        icon->setProperty("batteryLevel", 75);
        icon->setProperty("name", "clock");
        QVERIFY(!fill->isVisible());
    }
    void catalog() {
        QCOMPARE(model->count(), 61);
        QCOMPARE(model->customCount(), 7);
        QCOMPARE(model->matches(0, "oculta").size(), 0);
        QCOMPARE(model->matches(0, "aplicacion inedita").size(), 1);
        QCOMPARE(model->matches(2, "aplicación").size(), 1);
        QCOMPARE(model->matches(5, "Brave").size(), 1);
        QCOMPARE(model->matches(0, "Brave").first().toMap()["android"].toBool(), false);
        QCOMPARE(model->matches(0, "brave android").size(), 1);
        QCOMPARE(model->favorites().size(), 4);
        QCOMPARE(model->target()["name"].toString(), "Jarvis");
        QSignalSpy calls(model, &Catalog::activated);
        model->launch("/usr/bin/true");
        QCOMPARE(calls.size(), 0);
    }
    void keyboard() {
        QSignalSpy received(model, &Catalog::notice);
        key(Qt::Key_Return);
        QCOMPARE(received.size(), 0);
        type("archivos");
        QCOMPARE(root->property("query").toString(), "archivos");
        key(Qt::Key_Return);
        QCOMPARE(received.takeLast().first().toString(), "Vista previa de Tanatl");
        click("clear");
        QCOMPARE(root->property("query").toString(), "");
        key(Qt::Key_Tab);
        QCOMPARE(root->property("tab").toInt(), 1);
        key(Qt::Key_6, Qt::ControlModifier);
        QCOMPARE(root->property("tab").toInt(), 5);
        type("brave");
        key(Qt::Key_Return);
        QCOMPARE(received.takeLast().first().toString(), "Vista previa de Brave");
        key(Qt::Key_P, Qt::ControlModifier);
        QCOMPARE(model->favorites().size(), 5);
        key(Qt::Key_P, Qt::ControlModifier);
        QCOMPARE(model->favorites().size(), 4);
        key(Qt::Key_F10, Qt::ShiftModifier);
        QTRY_VERIFY(lookup("appMenu"));
        key(Qt::Key_Escape);
        QTRY_VERIFY(!lookup("appMenu"));
        QTRY_VERIFY(lookup("search")->hasActiveFocus());
    }
    void homePins() {
        click("tab5");
        auto before = model->homeApps().size();
        click("app0", Qt::RightButton);
        click("action3");
        QCOMPARE(model->homeApps().size(), before + 1);
        click("app0", Qt::RightButton);
        click("action3");
        QCOMPARE(model->homeApps().size(), before);
    }
    void replaceWhenFull() {
        for (const auto& app : model->matches(0, "test")) {
            if (model->homeApps().size() == 6)
                break;
            model->toggleHome(app.toMap()["key"].toString());
        }
        QCOMPARE(model->homeApps().size(), 6);
        auto before = model->homeApps();
        click("tab5");
        click("app0", Qt::RightButton);
        click("action3");
        QTRY_VERIFY(lookup("replace4"));
        key(Qt::Key_Escape);
        QCOMPARE(model->homeApps(), before);
        click("action3");
        click("replace4");
        QCOMPARE(model->homeApps()[4].toMap()["key"].toString(), "waydroid.com.brave.browser.desktop");
        QCOMPARE(model->homeApps().size(), 6);
        QCOMPARE(model->homeApps()[3], before[3]);
    }
    void pages() {
        QVERIFY(root->property("pages").toInt() >= 2);
        click("next");
        QCOMPARE(root->property("page").toInt(), 1);
        click("previous");
        QCOMPARE(root->property("page").toInt(), 0);
        key(Qt::Key_PageDown);
        QCOMPARE(root->property("page").toInt(), 1);
        key(Qt::Key_PageUp);
        QCOMPARE(root->property("page").toInt(), 0);
        key(Qt::Key_End);
        QCOMPARE(root->property("page").toInt(), root->property("pages").toInt() - 1);
        key(Qt::Key_Home);
        QCOMPARE(root->property("picked").toInt(), 0);
        key(Qt::Key_Right);
        QCOMPARE(root->property("picked").toInt(), 1);
        key(Qt::Key_Down);
        QVERIFY(root->property("picked").toInt() > 1);
        key(Qt::Key_Up);
        QCOMPARE(root->property("picked").toInt(), 1);
        key(Qt::Key_Up);
        key(Qt::Key_Up);
        QCOMPARE(root->property("dockIndex").toInt(), 0);
        key(Qt::Key_Right);
        QCOMPARE(root->property("dockIndex").toInt(), 1);
    }
    void wheelAndDrag() {
        auto at = center(lookup("app2"));
        auto scroll = [&](int angle) {
            QWheelEvent e(at, view->mapToGlobal(at), {}, QPoint(0, angle), Qt::NoButton, Qt::NoModifier,
                          Qt::NoScrollPhase, false);
            QCoreApplication::sendEvent(view, &e);
        };
        scroll(-45);
        scroll(-45);
        scroll(-45);
        QCOMPARE(root->property("page").toInt(), 1);
        scroll(120);
        QCOMPARE(root->property("page").toInt(), 0);
        QTest::qWait(180);
        QSignalSpy clicked(model, &Catalog::notice);
        QTest::mousePress(view, Qt::LeftButton, Qt::NoModifier, at);
        for (int i = 1; i <= 8; i++)
            QTest::mouseMove(view, at - QPoint(19 * i, 0), 9);
        QTest::mouseRelease(view, Qt::LeftButton, Qt::NoModifier, at - QPoint(152, 0), 10);
        QTRY_COMPARE_WITH_TIMEOUT(root->property("page").toInt(), 1, 650);
        QCOMPARE(clicked.size(), 0);
    }
    void mouse() {
        click("tab5");
        QCOMPARE(root->property("tab").toInt(), 5);
        click("app0", Qt::RightButton);
        QTRY_VERIFY(lookup("appMenu"));
        click("action1");
        QTRY_COMPARE(model->favorites().size(), 5);
        click("app0", Qt::RightButton);
        click("action2");
        QCOMPARE(model->target()["name"].toString(), "Brave");
        QSignalSpy actions(model, &Catalog::notice);
        click("sphere");
        QCOMPARE(actions.takeLast().first().toString(), "Vista previa de Brave");
        click("favorite0");
        QCOMPARE(actions.takeLast().first().toString(), "Vista previa de kitty");
        click("favorite4", Qt::MiddleButton);
        QCOMPARE(model->favorites().size(), 4);
        click("app1");
        QCOMPARE(actions.takeLast().first().toString(), "Vista previa de Jarvis");
        auto p = center(lookup("app0"));
        QTest::mousePress(view, Qt::LeftButton, Qt::NoModifier, p);
        QTest::qWait(590);
        QTest::mouseRelease(view, Qt::LeftButton, Qt::NoModifier, p);
        QTRY_VERIFY(lookup("appMenu"));
        key(Qt::Key_Escape);
    }
    void appearance() {
        click("personalize");
        QTRY_VERIFY(lookup("settingsPanel"));
        click("shape1");
        QCOMPARE(model->shape(), 1);
        click("tint3");
        QCOMPARE(model->tint(), 3);
        click("switch0");
        QCOMPARE(model->moving(), false);
        click("switch1");
        QCOMPARE(model->themed(), false);
        click("done");
        QTRY_VERIFY(!lookup("settingsPanel"));
        QTRY_VERIFY(lookup("search")->hasActiveFocus());
        key(Qt::Key_Comma, Qt::ControlModifier);
        QTRY_VERIFY(lookup("settingsPanel"));
        key(Qt::Key_Escape);
        QTRY_VERIFY(!lookup("settingsPanel"));
    }
    void sizes() {
        for (auto s : {QSize(1920, 1200), QSize(1366, 768), QSize(1024, 600), QSize(800, 1280),
                       QSize(390, 844), QSize(3840, 1080)}) {
            view->resize(s);
            QTRY_COMPARE(int(root->width()), s.width());
            QCoreApplication::processEvents();
            int n = root->property("perPage").toInt();
            QVERIFY(n > 0);
            for (int i = 0; i < n; ++i) {
                auto* item = lookup("app" + QString::number(i));
                QVERIFY(item);
                auto rect = item->mapRectToScene(item->boundingRect());
                QVERIFY2(root->boundingRect().contains(rect), qPrintable(QString::number(s.width())));
            }
            QVERIFY(root->boundingRect().contains(center(lookup("personalize"))));
            QVERIFY(root->boundingRect().contains(center(lookup("favorite0"))));
        }
    }
    void saveAndRead() {
        const auto settings = QDir::homePath() + "/config/dvg-orbita/preferencias.json";
        QVERIFY(!QFile::exists(settings));
        Catalog a(false, false);
        a.link("kitty.desktop");
        a.togglePin("brave-browser.desktop");
        a.configure(1, 4, false, false);
        Catalog b(false, false);
        QVERIFY(b.pinned("brave-browser.desktop"));
        QCOMPARE(b.target()["key"].toString(), "kitty.desktop");
        QCOMPARE(b.tint(), 4);
        QCOMPARE(b.shape(), 1);
        QVERIFY(!b.moving());
        QVERIFY(!b.themed());
        writeFile(settings, "bad");
        Catalog bad(false, false);
        bad.configure(1, 2, false, false);
        QFile f(settings);
        QVERIFY(f.open(QFile::ReadOnly));
        QCOMPARE(f.readAll(), "bad");
    }
};
int main(int argc, char** argv) {
    QTemporaryDir temp;
    if (!temp.isValid())
        return 2;
    auto path = temp.path().toUtf8();
    qputenv("HOME", path);
    qputenv("XDG_CONFIG_HOME", path + "/config");
    qputenv("XDG_DATA_HOME", path + "/share");
    qputenv("XDG_DATA_DIRS", path + "/other");
    qputenv("XDG_CACHE_HOME", path + "/cache");
    qputenv("XDG_CURRENT_DESKTOP", "Hyprland");
    qputenv("QT_QPA_PLATFORM", "offscreen");
    qputenv("QT_QUICK_BACKEND", "software");
    qputenv("GIO_USE_VFS", "local");
    QGuiApplication app(argc, argv);
    Checks c;
    return QTest::qExec(&c, argc, argv);
}
#include "test.moc"
