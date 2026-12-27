// SPDX-License-Identifier: GPL-3.0-or-later
#include "music.h"
#include <QBuffer>
#include <QFileInfo>
#include <QImageReader>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPainter>
#include <QPainterPath>
#include <QQuickWindow>
#include <QtConcurrentRun>
#include <algorithm>
#include <cmath>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

MusicLink::MusicLink(QObject* parent) : QObject(parent) {
    m_retry.setSingleShot(true);
    m_retry.setInterval(180);
    m_peer.setReadBufferSize(65536);
    connect(&m_retry, &QTimer::timeout, this, &MusicLink::subscribe);
    connect(&m_peer, &QLocalSocket::connected, this, [this] {
        m_retry.setInterval(180);
        subscribe();
    });
    const auto lost = [this] {
        clear();
        if (m_watching && !m_retry.isActive())
            m_retry.start(qMin(5000, m_retry.interval() * 2));
    };
    connect(&m_peer, &QLocalSocket::errorOccurred, this, lost);
    connect(&m_peer, &QLocalSocket::disconnected, this, lost);
    connect(&m_peer, &QLocalSocket::readyRead, this, &MusicLink::receive);
}

MusicLink::~MusicLink() {
    m_peer.disconnect(this);
    m_peer.abort();
}

void MusicLink::setWatching(bool value) {
    if (value == m_watching)
        return;
    m_watching = value;
    if (!value) {
        m_retry.stop();
        clear();
    }
    subscribe();
    Q_EMIT watchingChanged();
}

void MusicLink::setMotion(bool value) {
    if (value == m_motion)
        return;
    m_motion = value;
    if (!value)
        setPeak(0);
    if (m_watching)
        subscribe();
    Q_EMIT motionChanged();
}

void MusicLink::subscribe() {
    if (m_peer.state() == QLocalSocket::ConnectedState) {
        send({{"action", "watch"}, {"visible", m_watching}, {"motion", m_motion}});
    } else if (m_watching && m_peer.state() == QLocalSocket::UnconnectedState) {
        const auto session = QFileInfo(qEnvironmentVariable("HYPRLAND_INSTANCE_SIGNATURE")).fileName();
        const auto runtime = qEnvironmentVariable("XDG_RUNTIME_DIR");
        if (session.isEmpty() || session == ".." || !runtime.startsWith('/'))
            return;
        m_peer.connectToServer(runtime + "/xiuhcoatl/" + session + "/music");
    }
}

void MusicLink::send(const QJsonObject& message) {
    if (m_peer.state() == QLocalSocket::ConnectedState && m_peer.bytesToWrite() < 8192)
        m_peer.write(QJsonDocument(message).toJson(QJsonDocument::Compact) + '\n');
}

void MusicLink::control(const QString& action, qreal fraction) {
    if (!m_watching)
        return;
    if (action == "panel") {
        send({{"action", action}});
        return;
    }
    const auto key = m_track.value("key").toString();
    if (key.isEmpty() || !std::isfinite(fraction) || fraction < 0 || fraction > 1)
        return;
    if (action == "toggle" || action == "next" || action == "previous" || action == "seek")
        send({{"action", action}, {"key", key}, {"fraction", fraction}});
}

void MusicLink::setPeak(qreal value) {
    if (value != m_peak) {
        m_peak = value;
        Q_EMIT peakChanged();
    }
}

void MusicLink::setPosition(qreal value) {
    if (value != m_position) {
        m_position = value;
        Q_EMIT positionChanged();
    }
}

void MusicLink::clear() {
    setPosition(0);
    setPeak(0);
    if (!m_track.isEmpty()) {
        m_track.clear();
        Q_EMIT trackChanged();
    }
}

void MusicLink::receive() {
    while (m_peer.canReadLine()) {
        const auto data = m_peer.readLine();
        if (!m_watching || data.size() > 32768)
            continue;
        const auto obj = QJsonDocument::fromJson(data).object();
        if (obj.contains("enabled")) {
            auto track = obj.toVariantMap();
            if (track != m_track) {
                if (m_track.value("key") != track.value("key")) {
                    setPosition(0);
                    setPeak(0);
                }
                if (!track.value("playing").toBool())
                    setPeak(0);
                m_track = std::move(track);
                Q_EMIT trackChanged();
            }
        } else if (obj["peak"].isDouble() && m_motion && m_track.value("playing").toBool()) {
            setPeak(qBound(0., obj["peak"].toDouble() / 100., 1.));
        } else if (obj["position"].isDouble()) {
            setPosition(
                qBound(0., obj["position"].toDouble(), qMax(0., m_track.value("duration").toDouble())));
        }
    }
    if (m_peer.bytesAvailable() >= m_peer.readBufferSize())
        m_peer.abort();
}

namespace {
QImage readCover(const QUrl& url) {
    // MPRIS artwork is untrusted. Only local regular raster files, never a
    // remote URL, pipe, SVG with external links, or a complete audio file.
    if (!url.isLocalFile() || !url.host().isEmpty() || url.hasQuery() || url.hasFragment())
        return {};
    const auto name = url.toLocalFile();
    if (!name.startsWith('/') || name.contains(QChar::Null))
        return {};
    const int fd =
        ::open(QFile::encodeName(name).constData(), O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
    if (fd < 0)
        return {};
    QFile input;
    if (!input.open(fd, QIODevice::ReadOnly, QFileDevice::AutoCloseHandle)) {
        ::close(fd);
        return {};
    }
    constexpr int limit = 16 * 1024 * 1024;
    struct stat st{};
    if (::fstat(fd, &st) || !S_ISREG(st.st_mode) || st.st_size <= 0 || st.st_size > limit)
        return {};
    auto bytes = input.read(limit + 1);
    if (bytes.size() > limit)
        return {};
    QBuffer buffer(&bytes);
    buffer.open(QIODevice::ReadOnly);
    const auto format = QImageReader::imageFormat(&buffer);
    if (format != "jpeg" && format != "png" && format != "webp" && format != "bmp")
        return {};
    QImageReader reader(&buffer, format);
    const auto size = reader.size();
    if (size.isEmpty() || qint64(size.width()) * size.height() > 20000000)
        return {};
    reader.setAutoTransform(true);
    if (size.width() > 480 || size.height() > 480)
        reader.setScaledSize(size.scaled(480, 480, Qt::KeepAspectRatio));
    return reader.read().convertToFormat(QImage::Format_ARGB32_Premultiplied);
}

QColor mix(const QColor& a, const QColor& b, qreal t) {
    const auto component = [t](int x, int y) { return qRound(x + (y - x) * t); };
    return QColor(component(a.red(), b.red()), component(a.green(), b.green()),
                  component(a.blue(), b.blue()));
}
QColor alpha(QColor color, qreal opacity) {
    color.setAlphaF(qBound(0., opacity, 1.));
    return color;
}
} // namespace

MusicDial::MusicDial(QQuickItem* parent) : QQuickPaintedItem(parent) {
    setAntialiasing(true);
    m_timer.setTimerType(Qt::PreciseTimer);
    m_timer.setInterval(1000 / m_fps);
    connect(&m_timer, &QTimer::timeout, this, &MusicDial::advance);
    connect(&m_reader, &QFutureWatcher<QImage>::finished, this, [this] {
        if (m_loading != m_source) {
            m_loading.clear();
            loadCover();
            return;
        }
        m_cover = m_reader.result();
        m_loading.clear();
        update();
        Q_EMIT coverChanged();
    });
}

void MusicDial::setSource(const QVariantMap& value) {
    // Some players rewrite a single file for successive tracks.
    if (m_source == value)
        return;
    m_source = value;
    m_cover = {};
    m_history.fill(0);
    m_envelope = 0;
    loadCover();
    update();
    Q_EMIT sourceChanged();
    Q_EMIT coverChanged();
}

void MusicDial::loadCover() {
    // At most one decode in flight. Rapid skips only load the latest request.
    const QUrl artwork(m_source.value("art").toString());
    if (m_loading.isEmpty() && artwork.isLocalFile()) {
        m_loading = m_source;
        m_reader.setFuture(QtConcurrent::run(readCover, artwork));
    }
}

void MusicDial::setAccent(QColor color) {
    if (m_accent != color) {
        m_accent = color;
        update();
        Q_EMIT styleChanged();
    }
}
void MusicDial::setLight(QColor color) {
    if (m_light != color) {
        m_light = color;
        update();
        Q_EMIT styleChanged();
    }
}
void MusicDial::setProgress(qreal value) {
    if (m_progress != value) {
        m_progress = value;
        update();
        Q_EMIT progressChanged();
    }
}
void MusicDial::setPeak(qreal value) {
    if (m_peak != value) {
        m_peak = value;
        Q_EMIT peakChanged();
    }
}
void MusicDial::setRunning(bool value) {
    if (running() == value)
        return;
    if (value) {
        m_tick.start();
        m_timer.start();
    } else {
        m_timer.stop();
        m_history.fill(0);
        m_envelope = 0;
        update();
    }
    Q_EMIT runningChanged();
}
void MusicDial::setFps(int value) {
    m_fps = qBound(8, value, 30);
    m_timer.setInterval(1000 / m_fps);
    Q_EMIT fpsChanged();
}
void MusicDial::advance() {
    if (!isVisible() || !window() || !window()->isExposed())
        return;
    m_phase = std::fmod(m_phase + qMin<qint64>(150, m_tick.restart()) * .00053, 2 * M_PI);
    const auto sample = std::sqrt(qBound(0., m_peak, 1.));
    m_envelope += (sample - m_envelope) * (sample > m_envelope ? .82 : .26);
    std::move_backward(m_history.begin(), m_history.end() - 1, m_history.end());
    m_history.front() = m_envelope;
    update();
}

void MusicDial::paint(QPainter* p) {
    p->setRenderHint(QPainter::Antialiasing);
    p->setRenderHint(QPainter::SmoothPixmapTransform);
    p->translate(width() / 2, height() / 2);
    p->scale(width() / 360., height() / 360.);
    const auto circle = [](qreal r) { return QRectF(-r, -r, 2 * r, 2 * r); };
    const auto polar = [](qreal r, qreal a) { return QPointF(r * std::sin(a), -r * std::cos(a)); };
    const auto line = [p](QColor color, qreal w) {
        p->setPen(QPen(color, w, Qt::SolidLine, Qt::RoundCap));
        p->setBrush(Qt::NoBrush);
    };
    const auto ring = [&](qreal r, QColor c, qreal w) {
        line(c, w);
        p->drawEllipse(circle(r));
    };
    const auto sparkle = [&](QPointF center, QColor color, qreal radius) {
        QRadialGradient glow(center, radius);
        glow.setColorAt(0, QColor("#fffce3"));
        glow.setColorAt(.14, alpha(color, .96));
        glow.setColorAt(.48, alpha(color, .25));
        glow.setColorAt(1, alpha(color, 0));
        p->setPen(Qt::NoPen);
        p->setBrush(glow);
        p->drawEllipse(center, radius, radius);
    };
    const QColor ivory("#fff7df"), wine("#160d17");
    const qreal t = m_phase, power = m_envelope;
    const auto glint = mix(m_light, ivory, .67);

    // Moving specular highlights on the grooves, behind the radial peak trail.
    QConicalGradient vinyl(0, 0, 30 - t * 180 / M_PI);
    for (int i = 0; i < 2; ++i) {
        const qreal start = i * .5;
        vinyl.setColorAt(start, wine);
        vinyl.setColorAt(start + .095, mix(wine, m_accent, .08));
        vinyl.setColorAt(start + .16, mix(wine, m_light, .21));
        vinyl.setColorAt(start + .23, mix(wine, m_accent, .09));
        vinyl.setColorAt(start + .42, QColor("#080710"));
    }
    vinyl.setColorAt(1, wine);
    p->setPen(QPen(QBrush(vinyl), 62));
    p->drawEllipse(circle(123));
    for (int i = 0; i < 20; ++i)
        ring(94 + i * 2.8, alpha(m_light, i % 3 == 0 ? .115 : .048), .72);

    if (hasCover()) {
        p->save();
        QPainterPath crop;
        crop.addEllipse(circle(91));
        p->setClipPath(crop);
        p->fillRect(circle(92), QColor("#100811"));
        const qreal side = qMin(m_cover.width(), m_cover.height());
        p->drawImage(circle(91), m_cover,
                     QRectF((m_cover.width() - side) / 2, (m_cover.height() - side) / 2, side, side));
        p->restore();
    }
    ring(91.5, alpha(m_accent, .15 + power * .27), 10 + power * 9);
    ring(93, alpha(m_accent, .67), 4.6);
    ring(91, glint, 1.7);
    ring(99, alpha(m_light, .54), .9);
    // The most recent sample enters at the bottom and travels outwards on
    // both sides. These are time-domain levels, not inferred frequency bins.
    for (int i = 0; i < 96; ++i) {
        const auto a = (i + .5) * 2 * M_PI / 96;
        const auto value = m_history[i < 48 ? 47 - i : i - 48];
        const auto beam = .5 + .5 * std::sin(3 * a + 2 * t);
        const auto length = 4 + beam * 3 + value * (21 + 6 * std::sin(a * 5 + t));
        const auto color =
            mix(m_accent, m_light, qBound(0., .22 + .35 * std::cos(a * 2 - t) + value * .72, 1.));
        line(alpha(color, .64 + value * .34), 3.2);
        p->drawLine(polar(107, a), polar(107 + length, a));
        if (value > .18) {
            line(alpha(glint, .3 + value * .42), 1.9);
            p->drawPoint(polar(111 + length, a));
        }
    }
    for (int i = 0; i < 2; ++i) {
        const auto a = t + i * M_PI;
        line(alpha(m_light, .52), 1.35);
        p->drawArc(circle(101.5), int((90 - a * 180 / M_PI) * 16), 16 * 38);
        sparkle(polar(101.5, a), m_light, 7 + power * 5);
        sparkle(polar(138, -a * .999), m_accent, 6 + power * 8);
    }
    // Progress starts at twelve. Streams without a duration have a plain rim.
    ring(146, alpha(m_light, .22), 4.8);
    ring(153, alpha(m_light, .32), 1.1);
    if (m_progress >= 0) {
        const auto fraction = qBound(0., m_progress, 1.);
        const auto angle = int(-5760 * fraction);
        QConicalGradient elapsed(0, 0, 90);
        elapsed.setColorAt(0, m_light);
        elapsed.setColorAt(.68, m_light);
        elapsed.setColorAt(1, m_accent);
        line(alpha(m_light, .14), 10.2);
        p->drawArc(circle(146), 1440, angle);
        p->setPen(QPen(QBrush(elapsed), 4.6, Qt::SolidLine, Qt::RoundCap));
        p->drawArc(circle(146), 1440, angle);
        const auto point = polar(146, 2 * M_PI * fraction);
        sparkle(point, m_light, 15);
        p->translate(point);
        p->rotate(45 + 360 * fraction);
        p->setPen(QPen(wine, 1.35));
        p->setBrush(glint);
        p->drawRoundedRect(QRectF(-5, -5, 10, 10), 1.3, 1.3);
    }
}
