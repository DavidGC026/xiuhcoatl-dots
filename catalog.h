// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QHash>
#include <QObject>
#include <QQuickImageProvider>
#include <QTimer>
#include <QVariant>
#include <QVector>

struct Entry {
    QString key, name, fullName, icon, art, keywords, searchName, searchId, searchAlias;
    int tab = 4;
    bool android = false;
    QVariantMap map() const;
};

class Catalog final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList favorites READ favorites NOTIFY pinsChanged)
    Q_PROPERTY(QVariantList homeApps READ homeApps NOTIFY homeChanged)
    Q_PROPERTY(QVariantMap target READ target NOTIFY targetChanged)
    Q_PROPERTY(int count READ count CONSTANT)
    Q_PROPERTY(int customCount READ customCount CONSTANT)
    Q_PROPERTY(int shape READ shape NOTIFY designChanged)
    Q_PROPERTY(int tint READ tint NOTIFY designChanged)
    Q_PROPERTY(bool moving READ moving NOTIFY designChanged)
    Q_PROPERTY(bool themed READ themed NOTIFY designChanged)
    Q_PROPERTY(QVariantMap meters READ meters NOTIFY metersChanged)
    Q_PROPERTY(QVariantMap appearance READ appearance NOTIFY appearanceChanged)
    Q_PROPERTY(bool preview READ preview CONSTANT)
    Q_PROPERTY(bool gpu READ gpu NOTIFY gpuChanged)
  public:
    explicit Catalog(bool preview, bool gpu, QObject* parent = nullptr);
    int count() const { return m_entries.size(); }
    int customCount() const;
    int shape() const { return m_shape; }
    int tint() const { return m_tint; }
    bool moving() const { return m_moving; }
    bool themed() const { return m_themed; }
    bool preview() const { return m_preview; }
    bool gpu() const { return m_gpu; }
    QVariantList favorites() const;
    QVariantList homeApps() const;
    Q_INVOKABLE void replaceHome(const QString& previous, const QString& replacement);
    Q_INVOKABLE void toggleHome(const QString& key);
    Q_INVOKABLE bool inHome(const QString& key) const { return m_home.contains(key); }
    Q_INVOKABLE bool available(const QString& key) const { return m_indices.contains(key); }
    void syncPreferences();
    QString preferencesFile() const { return configPath(); }
    QVariantMap target() const;
    QVariantMap meters() const { return m_meters; }
    QVariantMap appearance() const { return m_appearance; }
    QString iconFor(const QString& id) const;
    Q_INVOKABLE QVariantList matches(int tab, const QString& query) const;
    Q_INVOKABLE bool pinned(const QString& key) const { return m_pins.contains(key); }
    Q_INVOKABLE void togglePin(const QString& key);
    Q_INVOKABLE void link(const QString& key);
    Q_INVOKABLE void configure(int shape, int tint, bool moving, bool themed);
    Q_INVOKABLE void launch(const QString& key);
    Q_INVOKABLE void staticFallback();
    void sample();
  Q_SIGNALS:
    void pinsChanged();
    void homeChanged();
    void designChanged();
    void targetChanged();
    void metersChanged();
    void appearanceChanged();
    void gpuChanged();
    void notice(QString message);
    void activated();

  private:
    void enumerate();
    void load();
    bool save();
    QString configPath() const;
    QString defaultTarget() const;
    QVector<Entry> m_entries;
    QHash<QString, int> m_indices;
    QStringList m_pins, m_home;
    QString m_target;
    int m_shape = 0, m_tint = 0;
    bool m_moving = true, m_themed = true, m_preview = false, m_gpu = true, m_damaged = false;
    QVariantMap m_meters, m_appearance;
    QTimer m_timer;
};

class SystemIcons final : public QQuickImageProvider {
  public:
    explicit SystemIcons(Catalog* data)
        : QQuickImageProvider(QQuickImageProvider::Image), catalog(data) {}
    QImage requestImage(const QString& id, QSize* size, const QSize& requested) override;

  private:
    Catalog* catalog;
};
