// SPDX-License-Identifier: GPL-3.0-or-later
#include "music.h"
#include <QDir>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QPainter>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <sys/stat.h>

namespace {
QJsonObject take(QLocalSocket* client) {
    return QJsonDocument::fromJson(client->readLine()).object();
}
QImage draw(MusicDial& dial) {
    QImage result(360, 360, QImage::Format_ARGB32_Premultiplied);
    result.fill(Qt::transparent);
    QPainter painter(&result);
    dial.paint(&painter);
    return result;
}
} // namespace

class MusicTest : public QObject {
    Q_OBJECT
    QTemporaryDir runtime;
    QString path;

  private Q_SLOTS:
    void initTestCase() {
        QVERIFY(runtime.isValid());
        qputenv("XDG_RUNTIME_DIR", runtime.path().toUtf8());
        qputenv("HYPRLAND_INSTANCE_SIGNATURE", "private");
        const auto folder = runtime.filePath("xiuhcoatl/private");
        QVERIFY(QDir().mkpath(folder));
        path = folder + "/music";
    }

    void subscribeAndControl() {
        QLocalServer server;
        QVERIFY(server.listen(path));
        MusicLink link;
        link.setMotion(true);
        QVERIFY(!server.hasPendingConnections());
        link.setWatching(true);
        QTRY_VERIFY(server.hasPendingConnections());
        auto client = server.nextPendingConnection();
        QTRY_VERIFY(client->canReadLine());
        auto watch = take(client);
        QCOMPARE(watch["action"].toString(), QString("watch"));
        QVERIFY(watch["visible"].toBool() && watch["motion"].toBool());

        // A partial frame, invalid data and several frames in one read.
        client->write("broken\n{\"enabled\":true,\"key\":\"uno\",");
        client->flush();
        QTest::qWait(22);
        QVERIFY(link.track().isEmpty());
        client->write("\"playing\":true,\"duration\":220}\n{\"position\":82.5}\n{\"peak\":74}\n");
        QTRY_COMPARE(link.peak(), .74);
        QCOMPARE(link.track().value("key").toString(), QString("uno"));
        QCOMPARE(link.position(), 82.5);
        link.control("seek", -1);
        link.control("something");
        link.control("seek", .625);
        QTRY_VERIFY(client->canReadLine());
        auto request = take(client);
        QCOMPARE(request["action"].toString(), QString("seek"));
        QCOMPARE(request["key"].toString(), QString("uno"));
        QCOMPARE(request["fraction"].toDouble(), .625);

        client->write("{\"enabled\":true,\"key\":\"dos\",\"duration\":8,\"playing\":false}\n"
                      "{\"position\":80}\n{\"peak\":89}\n");
        QTRY_COMPARE(link.position(), 8.);
        QCOMPARE(link.peak(), 0.);
        link.setMotion(false);
        QTRY_VERIFY(client->canReadLine());
        QVERIFY(!take(client)["motion"].toBool());
        link.setWatching(false);
        QVERIFY(link.track().isEmpty());
        QCOMPARE(link.position(), 0.);
        QTRY_VERIFY(client->canReadLine());
        QVERIFY(!take(client)["visible"].toBool());
        link.control("next");
        client->write("{\"enabled\":true,\"key\":\"oculto\"}\n");
        client->flush();
        QTest::qWait(40);
        QVERIFY(link.track().isEmpty());
        QVERIFY(!client->canReadLine());
    }

    void panelRestart() {
        QLocalServer server;
        QVERIFY(server.listen(path));
        MusicLink link;
        link.setWatching(true);
        QTRY_VERIFY(server.hasPendingConnections());
        auto client = server.nextPendingConnection();
        client->write("{\"enabled\":true,\"key\":\"prueba\"}\n");
        QTRY_VERIFY(!link.track().isEmpty());
        client->disconnectFromServer();
        QTRY_VERIFY(link.track().isEmpty());
        QTRY_VERIFY_WITH_TIMEOUT(server.hasPendingConnections(), 2000);
        auto second = server.nextPendingConnection();
        QTRY_VERIFY(second->canReadLine());
        QCOMPARE(take(second)["action"].toString(), QString("watch"));
        second->write("{\"enabled\":true}\n");
        QTRY_VERIFY(link.track().value("enabled").toBool());
        link.control("toggle");
        link.control("panel");
        QTRY_VERIFY(second->canReadLine());
        QCOMPARE(take(second)["action"].toString(), QString("panel"));
        link.setWatching(false);
    }

    void artworkAndProgress() {
        MusicDial dial;
        dial.setSize(QSizeF(360, 360));
        const auto empty = draw(dial);
        QCOMPARE(empty.pixelColor(180, 180).alpha(), 0);
        dial.setProgress(.38);
        QVERIFY(draw(dial) != empty);
        dial.setFps(200);
        QCOMPARE(dial.fps(), 30);
        dial.setRunning(true);
        QVERIFY(dial.running());
        dial.setRunning(false);
        QVERIFY(!dial.running());
        const auto file = runtime.filePath("álbum #1.png");
        const auto url = QUrl::fromLocalFile(file).toString(QUrl::FullyEncoded);
        QImage cover(140, 200, QImage::Format_RGB32);
        cover.fill(Qt::red);
        QVERIFY(cover.save(file));
        dial.setSource({{"art", url}, {"key", "a"}});
        QTRY_VERIFY(dial.hasCover());
        QCOMPARE(draw(dial).pixelColor(180, 180), QColor(Qt::red));
        cover.fill(Qt::blue);
        QVERIFY(cover.save(file));
        dial.setSource({{"art", url}, {"key", "b"}});
        QTRY_COMPARE(draw(dial).pixelColor(180, 180), QColor(Qt::blue));
        // Rapid skips while the first request is still in flight.
        dial.setSource({{"art", url}, {"key", "c"}});
        dial.setSource({{"art", "file:///missing.png"}, {"key", "d"}});
        dial.setSource({{"art", url}, {"key", "e"}});
        QTRY_VERIFY(dial.hasCover());
        dial.setSource({});
        QVERIFY(!dial.hasCover());
    }

    void restrictArtwork() {
        MusicDial dial;
        QImage image(10, 10, QImage::Format_RGB32);
        image.fill(Qt::green);
        const auto file = runtime.filePath("cover.png");
        QVERIFY(image.save(file));
        QVERIFY(QFile::link(file, file + ".link"));
        QVERIFY(::mkfifo(QFile::encodeName(file + ".pipe").constData(), 0600) == 0);
        QFile svg(file + ".svg");
        QVERIFY(svg.open(QIODevice::WriteOnly));
        svg.write("<svg xmlns='http://www.w3.org/2000/svg' width='10' height='10'/>");
        svg.close();
        for (const auto& tail : {".link", ".pipe", ".svg"}) {
            QSignalSpy loaded(&dial, &MusicDial::coverChanged);
            dial.setSource({{"art", QUrl::fromLocalFile(file + tail).toString()}});
            QTRY_VERIFY(loaded.size() >= 2);
            QVERIFY(!dial.hasCover());
        }
        dial.setSource({{"art", "https://invalid.example/cover.png"}});
        QVERIFY(!dial.hasCover());
        dial.setSource({{"art", "file://server/share/cover.jpg"}});
        QTest::qWait(50);
        QVERIFY(!dial.hasCover());
    }
};

QTEST_MAIN(MusicTest)
#include "music_test.moc"
