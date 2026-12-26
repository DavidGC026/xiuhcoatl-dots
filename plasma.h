// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QElapsedTimer>
#include <QQuickFramebufferObject>
#include <QTimer>

class Plasma : public QQuickFramebufferObject {
    Q_OBJECT
    Q_PROPERTY(int fps READ fps WRITE setFps NOTIFY fpsChanged)
    Q_PROPERTY(int shape MEMBER shape NOTIFY styleChanged)
    Q_PROPERTY(int tint MEMBER tint NOTIFY styleChanged)
    Q_PROPERTY(bool running READ running WRITE setRunning NOTIFY runningChanged)
    Q_PROPERTY(float pulse MEMBER pulse NOTIFY styleChanged)
  public:
    explicit Plasma(QQuickItem* parent = nullptr);
    Renderer* createRenderer() const override;
    int shape = 0, tint = 0;
    float pulse = 0;
    float seconds() const;
    int fps() const { return qRound(1000. / m_timer.interval()); }
    void setFps(int fps) {
        m_timer.setInterval(qRound(1000. / qBound(8, fps, 30)));
        Q_EMIT fpsChanged();
    }
    bool running() const { return m_timer.isActive(); }
    void setRunning(bool active);
  Q_SIGNALS:
    void styleChanged();
    void runningChanged();
    void failed();
    void fpsChanged();

  private:
    QTimer m_timer;
    QElapsedTimer m_clock;
    qint64 m_offset = 0;
};
