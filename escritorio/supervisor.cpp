// SPDX-License-Identifier: GPL-3.0-or-later
#include "home.h"
#include <QCoreApplication>
#include <QDateTime>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QLockFile>
#include <QProcess>
#include <QRegion>
#include <QStandardPaths>
#include <QTextStream>
#include <QTimer>
#include <csignal>
#include <sys/prctl.h>
#include <unistd.h>

namespace {
QString runtime() {
    return QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
}
QString ipcDir() {
    return runtime() + "/hypr/" + qEnvironmentVariable("HYPRLAND_INSTANCE_SIGNATURE");
}
QString socketPath() {
    return runtime() + "/orbita-inicio-" + QString::number(qHash(qgetenv("WAYLAND_DISPLAY"), 0), 16);
}
QJsonDocument query(const QByteArray& request) {
    QLocalSocket socket;
    socket.connectToServer(ipcDir() + "/.socket.sock");
    if (!socket.waitForConnected(300))
        return {};
    socket.write(request);
    socket.flush();
    QByteArray data;
    while (socket.state() == QLocalSocket::ConnectedState) {
        if (!socket.waitForReadyRead(350))
            break;
        data += socket.readAll();
        if (data.size() > 8000000)
            return {};
    }
    data += socket.readAll();
    return QJsonDocument::fromJson(data);
}
bool covered(const QJsonObject& screen) {
    if (screen.isEmpty() || !screen["dpmsStatus"].toBool(true) || screen["disabled"].toBool(false))
        return true;
    auto ws = screen["activeWorkspace"].toObject();
    const int workspace = ws["id"].toInt();
    bool flip = screen["transform"].toInt() % 2;
    const double scale = qMax(.25, screen["scale"].toDouble(1));
    int width = qRound(screen[flip ? "height" : "width"].toInt() / scale);
    int height = qRound(screen[flip ? "width" : "height"].toInt() / scale);
    const int x = screen["x"].toInt(), y = screen["y"].toInt();
    const QRect monitor(x, y, width, height);
    auto content = query("j/clients");
    if (!content.isArray())
        return false;
    QRegion area;
    for (const auto& node : content.array()) {
        auto window = node.toObject();
        if (window["hidden"].toBool() || !window["mapped"].toBool(true))
            continue;
        if (window["workspace"].toObject()["id"].toInt() != workspace && !window["pinned"].toBool())
            continue;
        if (window["fullscreen"].toInt() > 0)
            return true;
        if (window["floating"].toBool())
            continue;
        const auto at = window["at"].toArray(), size = window["size"].toArray();
        if (at.size() != 2 || size.size() != 2)
            continue;
        area +=
            monitor.intersected(QRect(at[0].toInt(), at[1].toInt(), size[0].toInt(), size[1].toInt()));
    }
    qint64 pixels = 0;
    for (auto r : area)
        pixels += qint64(r.width()) * r.height();
    return width > 0 && height > 0 && pixels > .72 * width * height;
}
class Supervisor final : public QObject {
    QLocalSocket events;
    QLocalServer commands;
    QProcess desktop;
    QTimer refresh;
    QString current;
    bool needed = false;
    bool exposed = true;
    int failures = 0;
    qint64 since = 0;

  public:
    ~Supervisor() override { stop(); }
    bool start() {
        QLocalServer::removeServer(socketPath());
        commands.setSocketOptions(QLocalServer::UserAccessOption);
        if (!commands.listen(socketPath()))
            return false;
        connect(&commands, &QLocalServer::newConnection, this, [this] {
            while (commands.hasPendingConnections()) {
                auto* conn = commands.nextPendingConnection();
                connect(conn, &QLocalSocket::disconnected, conn, &QObject::deleteLater);
                QTimer::singleShot(2000, conn, &QObject::deleteLater);
                auto answer = [this, conn] {
                    if (!conn->canReadLine())
                        return;
                    auto op = conn->readLine(64).trimmed();
                    if (op == "--detener-inicio") {
                        needed = false;
                        stop();
                    } else if (op == "--inicio") {
                        failures = 0;
                        refresh.start();
                    }
                    conn->write(desktop.state() == QProcess::NotRunning ? "Inicio en espera\n"
                                                                        : exposed ? "Inicio visible\n" : "Inicio cubierto\n");
                    conn->flush();
                    conn->disconnectFromServer();
                    if (op == "--detener-inicio")
                        QTimer::singleShot(0, qApp, &QCoreApplication::quit);
                };
                connect(conn, &QLocalSocket::readyRead, this, answer);
                answer();
            }
        });
        refresh.setSingleShot(true);
        refresh.setInterval(82);
        connect(&refresh, &QTimer::timeout, this, [this] { evaluate(); });
        auto env = QProcessEnvironment::systemEnvironment();
        env.insert("XIUH_DESKTOP_PIPE", "1");
        desktop.setProcessEnvironment(env);
        connect(&desktop, &QProcess::started, this, [this] { desktop.write(exposed ? "1" : "0"); });
        connect(&events, &QLocalSocket::readyRead, this, [this] {
            // No titles, application names or window history are retained.
            while (events.canReadLine()) {
                const auto kind = events.readLine().split('>').first();
                if (kind == "workspace" || kind == "workspacev2" || kind == "openwindow" ||
                    kind == "closewindow" || kind == "movewindow" || kind == "changefloatingmode" ||
                    kind == "fullscreen" || kind == "monitoradded" || kind == "monitorremoved" ||
                    kind == "configreloaded" || kind == "focusedmon" || kind == "activespecial" ||
                    kind == "moveworkspace" || kind == "togglegroup" || kind == "dpms") {
                    if (!refresh.isActive())
                        refresh.start();
                }
            }
        });
        connect(&events, &QLocalSocket::disconnected, qApp, &QCoreApplication::quit);
        events.connectToServer(ipcDir() + "/.socket2.sock");
        if (!events.waitForConnected(1350))
            return false;
        desktop.setProcessChannelMode(QProcess::ForwardedChannels);
        desktop.setChildProcessModifier([]() {
            prctl(PR_SET_PDEATHSIG, SIGTERM);
            if (getppid() == 1)
                _exit(1);
        });
        connect(&desktop, &QProcess::finished, this, [this](int, QProcess::ExitStatus) {
            if (!needed)
                return;
            if (QDateTime::currentMSecsSinceEpoch() - since > 12000)
                failures = 0;
            if (++failures < 3)
                QTimer::singleShot(600, this, [this] { evaluate(); });
        });
        evaluate();
        return true;
    }
    void evaluate() {
        auto response = query("j/monitors");
        if (!response.isArray())
            return;
        auto screens = response.array();
        QJsonObject chosen;
        for (const auto& node : screens) {
            auto s = node.toObject();
            if (s["disabled"].toBool())
                continue;
            if (chosen.isEmpty() || s["focused"].toBool())
                chosen = s;
            if (s["name"].toString().startsWith("eDP")) {
                chosen = s;
                break;
            }
        }
        const QString name = chosen["name"].toString();
        if (current != name) {
            needed = false;
            stop();
            current = name;
        }
        needed = !name.isEmpty();
        if (!needed)
            return;
        const bool shown = !covered(chosen);
        if (desktop.state() != QProcess::NotRunning) {
            if (shown != exposed && desktop.state() == QProcess::Running)
                desktop.write(shown ? "1" : "0");
            exposed = shown;
            return;
        }
        exposed = shown;
        if (failures >= 3)
            return;
        QStringList args{"--home-layer", current};
        if (failures > 0)
            args << "--static";
        since = QDateTime::currentMSecsSinceEpoch();
        desktop.start(QCoreApplication::applicationFilePath(), args);
    }
    void stop() {
        if (desktop.state() == QProcess::NotRunning)
            return;
        desktop.terminate();
        if (!desktop.waitForFinished(950)) {
            desktop.kill();
            desktop.waitForFinished(480);
        }
    }
};
} // namespace
int runSupervisor(QCoreApplication& app, const QString& operation) {
    if (qEnvironmentVariableIsEmpty("HYPRLAND_INSTANCE_SIGNATURE") || runtime().isEmpty())
        return 2;
    QLocalSocket existing;
    existing.connectToServer(socketPath());
    if (existing.waitForConnected(320)) {
        existing.write(operation.toUtf8() + "\n");
        existing.flush();
        existing.waitForReadyRead(1550);
        QTextStream(stdout) << existing.readAll();
        return 0;
    }
    if (operation != "--inicio") {
        QTextStream(stdout) << "Inicio detenido\n";
        return 0;
    }
    QLockFile lock(socketPath() + ".lock");
    if (!lock.tryLock(240))
        return 0;
    Supervisor s;
    if (!s.start())
        return 3;
    return app.exec();
}
