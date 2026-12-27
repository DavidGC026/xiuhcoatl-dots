// SPDX-License-Identifier: GPL-3.0-or-later
#include <QQmlContext>
#include <QQmlEngine>
#include <QQmlPropertyMap>
#include <QQuickImageProvider>
#include <QQuickItem>
#include <QQuickView>
#include <QtTest/QTest>
#include <memory>

class Frames : public QQuickImageProvider {
  public:
    Frames() : QQuickImageProvider(Image) {}
    QImage requestImage(const QString& id, QSize* size, const QSize&) override {
        QImage image(id == "display" ? QSize(1280, 800) : QSize(502, 312), QImage::Format_RGB32);
        image.fill(Qt::darkRed);
        if (size)
            *size = image.size();
        return image;
    }
};

class SelectorTest : public QObject {
    Q_OBJECT
    int commits = 0, cancels = 0;
    QRectF result;
    int target = -1;

  public:
    Q_INVOKABLE void commit(const QString& screen, const QRectF& rect, int index) {
        QCOMPARE(screen, "lab");
        ++commits;
        result = rect;
        target = index;
    }
    Q_INVOKABLE void cancel() { ++cancels; }

  private Q_SLOTS:
    void interactions() {
#if QT_VERSION >= QT_VERSION_CHECK(6, 11, 0)
        std::unique_ptr<QQmlPropertyMap> state{QQmlPropertyMap::create()};
#else
        auto state = std::make_unique<QQmlPropertyMap>();
#endif
        state->insert({{"standalone", false},
                       {"monitor", "lab"},
                       {"mode", "region"},
                       {"video", false},
                       {"edit", false},
                       {"recording", false},
                       {"audio", "off"}});
        QQuickView view;
        view.setResizeMode(QQuickView::SizeRootObjectToView);
        view.resize(1280, 800);
        view.engine()->addImageProvider("still", new Frames);
        QVariantMap win{{"id", "abc"}, {"label", "Prueba"}, {"x", 0},    {"y", 80},      {"w", 472},
                        {"h", 312},    {"left", -30},       {"top", 80}, {"width", 502}, {"height", 312}};
        QVariantMap display{{"name", "lab"}, {"scale", 1}, {"windows", QVariantList{win}}};
        auto* ctx = view.rootContext();
        ctx->setContextProperty("session", this);
        ctx->setContextProperty("techFont", "Sans");
        ctx->setContextProperty("displayInfo", display);
        ctx->setContextProperty("frameSize", view.size());
        ctx->setContextProperty("actionState", state.get());
        view.setSource(QUrl("qrc:/qml/Capture.qml"));
        QCOMPARE(view.status(), QQuickView::Ready);
        view.show();
        QVERIFY(QTest::qWaitForWindowExposed(&view));
        auto* root = view.rootObject();
        auto key = [&](Qt::Key k, Qt::KeyboardModifiers mod = Qt::NoModifier) {
            QTest::keyClick(&view, k, mod);
            QCoreApplication::processEvents();
        };
        auto click = [&](int x, int y) {
            QTest::mouseClick(&view, Qt::LeftButton, Qt::NoModifier, {x, y});
            QCoreApplication::processEvents();
        };
        QVERIFY(!root->property("valid").toBool());
        key(Qt::Key_Return);
        QCOMPARE(commits, 0);
        QTest::mousePress(&view, Qt::LeftButton, Qt::NoModifier, {573, 505});
        QTest::mouseMove(&view, {200, 206});
        QTest::mouseRelease(&view, Qt::LeftButton, Qt::NoModifier, {200, 206});
        QCOMPARE(root->property("region").toRectF(), QRectF(200, 206, 373, 299));
        QCOMPARE(root->property("dimensions").toString(), "373 × 299");
        click(708, 659);
        QVERIFY(state->value("video").toBool());
        QCOMPARE(root->property("dimensions").toString(), "372 × 298");
        click(562, 659);
        QVERIFY(!state->value("video").toBool());
        key(Qt::Key_Right, Qt::ShiftModifier);
        key(Qt::Key_Down, Qt::ControlModifier);
        key(Qt::Key_Return);
        QCOMPARE(result, QRectF(210, 206, 373, 300));
        QCOMPARE(commits, 1);
        key(Qt::Key_P);
        key(Qt::Key_G);
        key(Qt::Key_Return);
        QCOMPARE(result, QRectF(0, 0, 1280, 800));
        QCOMPARE(target, -1);
        key(Qt::Key_V);
        key(Qt::Key_Return);
        QCOMPARE(target, 0);
        QCOMPARE(result, QRectF(0, 80, 472, 312));
        key(Qt::Key_C);
        QTRY_VERIFY(root->property("valid").toBool());
        QCOMPARE(root->property("dimensions").toString(), "502 × 312");
        key(Qt::Key_R);
        QCOMPARE(root->property("area").toRectF(), QRectF(210, 206, 373, 300));
        key(Qt::Key_Space);
        QVERIFY(root->property("upper").toBool());
        key(Qt::Key_E);
        QVERIFY(state->value("edit").toBool());
        key(Qt::Key_Escape);
        QCOMPARE(cancels, 1);
        QCOMPARE(commits, 3);
    }
};
QTEST_MAIN(SelectorTest)
#include "selector.moc"
