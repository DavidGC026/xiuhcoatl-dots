// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QObject>
#include <QVariantList>
class QQuickView;
class QGuiApplication;
class QCoreApplication;
class QCommandLineParser;

int runSupervisor(QCoreApplication& app, const QString& operation);
int runDesktop(QGuiApplication& app, const QCommandLineParser& args, bool gpu);

class DesktopActions final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool exposed READ exposed NOTIFY exposureChanged)
  public:
    bool exposed() const { return m_exposed; }
    explicit DesktopActions(QQuickView* view, bool preview);
    Q_INVOKABLE void regions(const QVariantList& items);
    Q_INVOKABLE void openDrawer(bool settings);
  Q_SIGNALS:
    void exposureChanged();
    void previewNotice(QString text);

  private:
    void open(const QStringList& args);
    QQuickView* view;
    bool preview;
    bool m_exposed = true;
};
