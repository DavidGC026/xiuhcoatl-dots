// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QElapsedTimer>
#include <QFutureWatcher>
#include <QImage>
#include <QLocalSocket>
#include <QQuickPaintedItem>
#include <QTimer>
#include <QUrl>
#include <QVariantMap>
#include <array>

// The native Home surface follows a single session peer owned by Quickshell.
// Never persist player metadata, nor put titles, artwork or commands on argv.
class MusicLink : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool watching READ watching WRITE setWatching NOTIFY watchingChanged)
    Q_PROPERTY(bool motion READ motion WRITE setMotion NOTIFY motionChanged)
    Q_PROPERTY(QVariantMap track READ track NOTIFY trackChanged)
    Q_PROPERTY(qreal position READ position NOTIFY positionChanged)
    Q_PROPERTY(qreal peak READ peak NOTIFY peakChanged)
  public:
    explicit MusicLink(QObject* parent = nullptr);
    ~MusicLink() override;
    bool watching() const { return m_watching; }
    bool motion() const { return m_motion; }
    void setWatching(bool value);
    void setMotion(bool value);
    QVariantMap track() const { return m_track; }
    qreal position() const { return m_position; }
    qreal peak() const { return m_peak; }
    Q_INVOKABLE void control(const QString& action, qreal fraction = 0);

  Q_SIGNALS:
    void watchingChanged();
    void motionChanged();
    void trackChanged();
    void positionChanged();
    void peakChanged();

  private:
    void subscribe();
    void receive();
    void clear();
    void send(const QJsonObject& message);
    void setPeak(qreal value);
    void setPosition(qreal value);
    QVariantMap m_track;
    QLocalSocket m_peer;
    QTimer m_retry;
    bool m_watching = false, m_motion = false;
    qreal m_position = 0, m_peak = 0;
};

// A small scene, shared by the OpenGL and software renderers. The centre art
// stays still while grooves, transient peaks, and two particles orbit it.
class MusicDial : public QQuickPaintedItem {
    Q_OBJECT
    Q_PROPERTY(QVariantMap source READ source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(bool hasCover READ hasCover NOTIFY coverChanged)
    Q_PROPERTY(QColor accent READ accent WRITE setAccent NOTIFY styleChanged)
    Q_PROPERTY(QColor light READ light WRITE setLight NOTIFY styleChanged)
    Q_PROPERTY(qreal progress READ progress WRITE setProgress NOTIFY progressChanged)
    Q_PROPERTY(qreal peak READ peak WRITE setPeak NOTIFY peakChanged)
    Q_PROPERTY(bool running READ running WRITE setRunning NOTIFY runningChanged)
    Q_PROPERTY(int fps READ fps WRITE setFps NOTIFY fpsChanged)
  public:
    explicit MusicDial(QQuickItem* parent = nullptr);
    void paint(QPainter* painter) override;
    QVariantMap source() const { return m_source; }
    bool hasCover() const { return !m_cover.isNull(); }
    QColor accent() const { return m_accent; }
    QColor light() const { return m_light; }
    qreal progress() const { return m_progress; }
    qreal peak() const { return m_peak; }
    bool running() const { return m_timer.isActive(); }
    int fps() const { return m_fps; }
    void setSource(const QVariantMap& value);
    void setAccent(QColor value);
    void setLight(QColor value);
    void setProgress(qreal value);
    void setPeak(qreal value);
    void setRunning(bool value);
    void setFps(int value);
  Q_SIGNALS:
    void sourceChanged();
    void coverChanged();
    void styleChanged();
    void progressChanged();
    void peakChanged();
    void runningChanged();
    void fpsChanged();

  private:
    void loadCover();
    void advance();
    QFutureWatcher<QImage> m_reader;
    QVariantMap m_source, m_loading;
    QImage m_cover;
    QTimer m_timer;
    QElapsedTimer m_tick;
    std::array<qreal, 48> m_history{};
    qreal m_peak = 0, m_envelope = 0, m_phase = 0, m_progress = -1;
    QColor m_accent = QColor(0xe41334), m_light = QColor(0xffd881);
    int m_fps = 20;
};
