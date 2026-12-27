// SPDX-License-Identifier: GPL-3.0-or-later
#include "catalog.h"
#include <QCollator>
#include <QDir>
#include <QFile>
#include <QFileSystemWatcher>
#include <QIcon>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPainter>
#include <QSaveFile>
#include <QSet>
#include <QStandardPaths>
#include <QStorageInfo>
#include <algorithm>
#include <gio/gdesktopappinfo.h>
#include <memory>

namespace {
QString str(const char* p) {
    return p ? QString::fromUtf8(p) : QString();
}
QByteArray readData(const QString& path) {
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly))
        return {};
    return f.readAll();
}
QString normalize(const QString& text) {
    auto s = text.normalized(QString::NormalizationForm_KD).toCaseFolded();
    QString result;
    result.reserve(s.size());
    for (QChar c : s) {
        if (c.category() == QChar::Mark_NonSpacing)
            continue;
        if (c.isLetterOrNumber() || c == '+' || c == '#')
            result += c;
        else if (!result.isEmpty() && result.back() != ' ')
            result += ' ';
    }
    if (result.endsWith(' '))
        result.chop(1);
    return result;
}
int classify(const QString& categories) {
    const auto cats = categories.split(';', Qt::SkipEmptyParts);
    for (const QString& s : cats) {
        if (s == "Network" || s == "WebBrowser" || s == "InstantMessaging" || s == "Email")
            return 1;
        if (s == "Office" || s == "Development" || s == "Education" || s == "TextEditor" ||
            s == "Science")
            return 2;
        if (s == "AudioVideo" || s == "Audio" || s == "Video" || s == "Game" || s == "Graphics" ||
            s == "Photography")
            return 3;
    }
    return 4;
}
QString baseId(QString id) {
    if (id.endsWith(".desktop"))
        id.chop(8);
    return id;
}
QString iconName(GAppInfo* app) {
    GIcon* icon = g_app_info_get_icon(app);
    if (!icon)
        return {};
    if (G_IS_THEMED_ICON(icon)) {
        const auto names = g_themed_icon_get_names(G_THEMED_ICON(icon));
        if (names && *names)
            return str(*names);
    }
    if (G_IS_FILE_ICON(icon)) {
        auto path = g_file_get_path(g_file_icon_get_file(G_FILE_ICON(icon)));
        auto result = str(path);
        g_free(path);
        return result;
    }
    return {};
}
} // namespace
QVariantMap Entry::map() const {
    return {{"key", key},
            {"name", name},
            {"fullName", fullName},
            {"tab", tab},
            {"android", android},
            {"art", art.isEmpty() ? QString() : "qrc:/assets/icons/" + art + ".png"},
            {"system", "image://desktop/" + QString::fromLatin1(key.toUtf8().toHex())}};
}
Catalog::Catalog(bool preview, bool gpu, QObject* parent)
    : QObject(parent), m_preview(preview), m_gpu(gpu) {
    enumerate();
    load();
    sample();
    m_timer.setTimerType(Qt::CoarseTimer);
    connect(&m_timer, &QTimer::timeout, this, &Catalog::sample);
    m_timer.start(5000);
    // The shell publishes only the style and a short-lived activity enum.
    // Watch the directory because atomic writes replace the file's inode.
    const auto session = QFileInfo(qEnvironmentVariable("HYPRLAND_INSTANCE_SIGNATURE")).fileName();
    const auto runtime = qEnvironmentVariable("XDG_RUNTIME_DIR");
    if (!m_preview && !session.isEmpty() && !runtime.isEmpty()) {
        const auto dir = runtime + "/xiuhcoatl/" + session;
        const auto path = dir + "/orbita.json";
        auto sync = [this, path]() {
            QFile file(path);
            if (!file.open(QIODevice::ReadOnly))
                return;
            auto obj = QJsonDocument::fromJson(file.read(1024)).object();
            if (obj.isEmpty() || obj.toVariantMap() == m_appearance)
                return;
            m_appearance = obj.toVariantMap();
            Q_EMIT appearanceChanged();
        };
        auto* watcher = new QFileSystemWatcher(this);
        watcher->addPath(dir);
        connect(watcher, &QFileSystemWatcher::directoryChanged, this, sync);
        sync();
    }
}
void Catalog::enumerate() {
    auto mapping = QJsonDocument::fromJson(readData(":/assets/apps.json")).object();
    QSet<QString> seen;
    GList* apps = g_app_info_get_all();
    for (auto i = apps; i; i = i->next) {
        auto info = G_APP_INFO(i->data);
        if (!G_IS_DESKTOP_APP_INFO(info) || !g_app_info_should_show(info))
            continue;
        auto file = G_DESKTOP_APP_INFO(info);
        Entry app;
        app.key = str(g_app_info_get_id(info));
        if (!app.key.endsWith(".desktop") || seen.contains(app.key))
            continue;
        seen.insert(app.key);
        const auto id = baseId(app.key);
        const auto meta = mapping[id].toArray();
        app.android = id.startsWith("waydroid.");
        app.tab = app.android ? 5 : classify(str(g_desktop_app_info_get_categories(file)));
        app.fullName = str(g_app_info_get_display_name(info));
        if (app.fullName.isEmpty())
            app.fullName = id;
        QString alias;
        if (meta.size() >= 4) {
            app.art = meta.at(0).toString();
            app.tab = meta.at(1).toInt(app.tab);
            app.name = meta.at(2).toString();
            alias = meta.at(3).toString();
        } else if (app.android) {
            app.art = mapping[id.mid(9)].toArray().at(0).toString();
        }
        if (!QFile::exists(":/assets/icons/" + app.art + ".png"))
            app.art.clear();
        if (app.name.isEmpty())
            app.name = app.fullName;
        app.icon = iconName(info);
        auto keys = g_desktop_app_info_get_keywords(file);
        QStringList terms{str(g_app_info_get_name(info)), str(g_desktop_app_info_get_generic_name(file)),
                          str(g_app_info_get_description(info)), str(g_app_info_get_executable(info))};
        for (auto k = keys; k && *k; k++)
            terms << str(*k);
        app.searchName = normalize(app.name);
        app.searchId = normalize(id);
        app.searchAlias = normalize(app.fullName + " " + alias +
                                    (app.android ? " android waydroid" : " linux escritorio"));
        app.keywords = normalize(terms.join(" "));
        m_entries.append(std::move(app));
    }
    g_list_free_full(apps, g_object_unref);
    QCollator cmp(QLocale("es_MX"));
    cmp.setNumericMode(true);
    cmp.setCaseSensitivity(Qt::CaseInsensitive);
    std::sort(m_entries.begin(), m_entries.end(), [&](const Entry& a, const Entry& b) {
        const int n = cmp.compare(a.name, b.name);
        if (n)
            return n < 0;
        if (a.android != b.android)
            return !a.android;
        return a.key < b.key;
    });
    for (int i = 0; i < m_entries.size(); i++)
        m_indices.insert(m_entries[i].key, i);
}
int Catalog::customCount() const {
    return int(std::count_if(m_entries.cbegin(), m_entries.cend(),
                             [](const Entry& e) { return !e.art.isEmpty(); }));
}
QVariantList Catalog::matches(int tab, const QString& query) const {
    auto q = normalize(query);
    auto words = q.split(' ', Qt::SkipEmptyParts);
    QVector<std::pair<int, int>> scores;
    for (int i = 0; i < m_entries.size(); ++i) {
        const auto& e = m_entries[i];
        if (tab != 0 && e.tab != tab)
            continue;
        int points = 0;
        for (const auto& w : words) {
            if (e.searchName == w)
                points += 160;
            else if (e.searchName.startsWith(w))
                points += 110;
            else if (e.searchName.contains(" " + w))
                points += 92;
            else if (e.searchName.contains(w))
                points += 79;
            else if (e.searchAlias.startsWith(w) || e.searchAlias.contains(" " + w))
                points += 55;
            else if (e.searchId.contains(w))
                points += 34;
            else if (e.searchAlias.contains(w))
                points += 29;
            else if (w.size() > 2 && e.keywords.contains(w))
                points += 14;
            else {
                points = -1;
                break;
            }
        }
        if (points < 0)
            continue;
        if (!q.isEmpty()) {
            if (e.searchName == q)
                points += 280;
            if (m_pins.contains(e.key))
                points += 6;
            if (!e.android)
                points += 1;
        }
        scores.append({-points, i});
    }
    if (!q.isEmpty())
        std::sort(scores.begin(), scores.end());
    QVariantList result;
    result.reserve(scores.size());
    for (auto [_, index] : scores)
        result << m_entries[index].map();
    return result;
}
QString Catalog::iconFor(const QString& id) const {
    int i = m_indices.value(id, -1);
    return i >= 0 ? m_entries[i].icon : QString();
}
QImage SystemIcons::requestImage(const QString& id, QSize* size, const QSize& requested) {
    auto key = QString::fromUtf8(QByteArray::fromHex(id.toLatin1()));
    auto name = catalog->iconFor(key);
    QIcon icon = QDir::isAbsolutePath(name) ? QIcon(name) : QIcon::fromTheme(name);
    int px = qBound(32, requested.isValid() ? requested.width() : 144, 512);
    QImage out(px, px, QImage::Format_ARGB32_Premultiplied);
    out.fill(Qt::transparent);
    QPainter p(&out);
    p.setRenderHint(QPainter::Antialiasing);
    const auto pic = icon.pixmap(px, px);
    if (!pic.isNull()) {
        auto rect = QRect(QPoint(0, 0), pic.size().scaled(px, px, Qt::KeepAspectRatio));
        rect.moveCenter(out.rect().center());
        p.drawPixmap(rect, pic);
    } else {
        p.setPen(Qt::NoPen);
        p.setBrush(QColor("#ffd881"));
        for (int j = 0; j < 4; ++j)
            p.drawRoundedRect(
                QRectF((j % 2 ? .55 : .08) * px, (j / 2 ? .55 : .08) * px, .37 * px, .37 * px), .07 * px,
                .07 * px);
    }
    if (size)
        *size = out.size();
    return out;
}
QString Catalog::configPath() const {
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) +
           "/dvg-orbita/preferencias.json";
}
QString Catalog::defaultTarget() const {
    for (QString id :
         {"com.dvguzman.jarvis.desktop", "jarvis.desktop", "waydroid.com.dvguzman.jarvis.desktop"})
        if (m_indices.contains(id))
            return id;
    return {};
}
void Catalog::syncPreferences() {
    if (m_preview)
        return;
    auto already = m_home;
    auto pinned = m_pins;
    auto selected = m_target;
    auto style = std::tuple(m_shape, m_tint, m_moving, m_themed);
    load();
    if (already != m_home)
        Q_EMIT homeChanged();
    if (pinned != m_pins)
        Q_EMIT pinsChanged();
    if (selected != m_target)
        Q_EMIT targetChanged();
    if (style != std::tuple(m_shape, m_tint, m_moving, m_themed))
        Q_EMIT designChanged();
}
void Catalog::load() {
    m_pins.clear();
    m_home.clear();
    const QString path = configPath();
    const auto d = QJsonDocument::fromJson(readData(path));
    m_damaged = QFile::exists(path) && (!d.isObject() || d.object()["version"].toInt() != 1);
    auto values = d.object();
    m_shape = qBound(0, values["shape"].toInt(), 2);
    m_tint = qBound(0, values["tint"].toInt(), 4);
    m_moving = values["motion"].toBool(true);
    m_themed = values["dvg"].toBool(true);
    m_target = values["target"].toString(defaultTarget());
    if (!m_indices.contains(m_target))
        m_target.clear();
    auto addHome = [&](const QString& id) {
        if (m_home.size() < 6 && m_indices.contains(id) && !m_home.contains(id))
            m_home << id;
    };
    if (values["home"].isArray()) {
        for (auto item : values["home"].toArray())
            addHome(item.toString());
    } else {
        for (QString id : {"subsonic-player", "org.telegram.desktop", "com.rtosta.zapzap", "chatgpt",
                           "com.anthropic.Claude", "code-oss", "firefox", "brave-browser", "org.kde.kate",
                           "org.kde.gwenview", "onlyoffice-desktopeditors", "org.kde.dolphin"})
            addHome(id + ".desktop");
    }
    auto add = [&](QString id) {
        if (!m_indices.contains(id))
            id += ".desktop";
        if (m_indices.contains(id) && !m_pins.contains(id) && m_pins.size() < 8)
            m_pins << id;
    };
    if (values["pins"].isArray()) {
        for (auto item : values["pins"].toArray())
            add(item.toString());
    } else {
        // First run mirrors the four DVG launchers. No external profile is read.
        for (auto id : {"kitty", "com.dvguzman.tanatl", "com.dvg.browser", "dvg-software"})
            add(id);
        if (m_pins.isEmpty())
            for (auto id : {"firefox", "org.kde.dolphin", "org.kde.konsole"})
                add(id);
    }
}
bool Catalog::save() {
    if (m_preview)
        return true;
    if (m_damaged) {
        Q_EMIT notice("No se guardó el cambio. Revisa preferencias.json.");
        return false;
    }
    QJsonObject values{{"version", 1},
                       {"shape", m_shape},
                       {"tint", m_tint},
                       {"motion", m_moving},
                       {"dvg", m_themed},
                       {"target", m_target},
                       {"home", QJsonArray::fromStringList(m_home)},
                       {"pins", QJsonArray::fromStringList(m_pins)}};
    auto data = QJsonDocument(values).toJson(QJsonDocument::Indented);
    auto path = configPath();
    QSaveFile f(path);
    if (!QDir().mkpath(QFileInfo(path).absolutePath()) || !f.open(QIODevice::WriteOnly) ||
        f.write(data) != data.size() || !f.commit()) {
        Q_EMIT notice("No pude guardar tus preferencias.");
        return false;
    }
    return true;
}
QVariantList Catalog::favorites() const {
    QVariantList pins;
    for (const auto& id : m_pins)
        if (m_indices.contains(id))
            pins << m_entries[m_indices[id]].map();
    return pins;
}
QVariantMap Catalog::target() const {
    if (!m_indices.contains(m_target))
        return {};
    return m_entries[m_indices[m_target]].map();
}
void Catalog::togglePin(const QString& key) {
    if (!m_indices.contains(key))
        return;
    const auto previous = m_pins;
    bool remove = m_pins.contains(key);
    if (remove)
        m_pins.removeAll(key);
    else if (m_pins.size() == 8) {
        Q_EMIT notice("Ya tienes 8 favoritas. Quita una antes de fijar otra.");
        return;
    } else
        m_pins << key;
    if (!save()) {
        m_pins = previous;
        return;
    }
    Q_EMIT pinsChanged();
    Q_EMIT notice(remove ? "Se quitó de favoritas" : "Se agregó a favoritas");
}
QVariantList Catalog::homeApps() const {
    QVariantList result;
    for (const auto& key : m_home)
        if (m_indices.contains(key))
            result << m_entries[m_indices[key]].map();
    return result;
}
void Catalog::replaceHome(const QString& previous, const QString& replacement) {
    const int i = m_home.indexOf(previous);
    if (i < 0 || !m_indices.contains(replacement) || m_home.contains(replacement))
        return;
    m_home[i] = replacement;
    if (!save()) {
        m_home[i] = previous;
        return;
    }
    Q_EMIT homeChanged();
    Q_EMIT notice(m_entries[m_indices[replacement]].name + " ya está en Inicio");
}
void Catalog::toggleHome(const QString& key) {
    if (!m_indices.contains(key))
        return;
    const auto previous = m_home;
    const bool remove = m_home.contains(key);
    if (remove)
        m_home.removeAll(key);
    else if (m_home.size() >= 6) {
        Q_EMIT notice("Ya hay 6 apps en Inicio. Quita una para hacer espacio.");
        return;
    } else
        m_home << key;
    if (!save()) {
        m_home = previous;
        return;
    }
    Q_EMIT homeChanged();
    Q_EMIT notice(remove ? "Se quitó de Inicio" : "Se agregó a Inicio");
}
void Catalog::link(const QString& key) {
    if (!key.isEmpty() && !m_indices.contains(key))
        return;
    const auto old = m_target;
    m_target = key;
    if (!save()) {
        m_target = old;
        return;
    }
    Q_EMIT targetChanged();
    Q_EMIT notice(key.isEmpty() ? "Esfera sin acceso directo"
                                : "Esfera vinculada a " + target()["name"].toString());
}
void Catalog::configure(int shape, int tint, bool moving, bool themed) {
    if (shape < 0 || shape > 2 || tint < 0 || tint > 4)
        return;
    auto old = std::tuple(m_shape, m_tint, m_moving, m_themed);
    m_shape = shape;
    m_tint = tint;
    m_moving = moving;
    m_themed = themed;
    if (!save()) {
        std::tie(m_shape, m_tint, m_moving, m_themed) = old;
        return;
    }
    Q_EMIT designChanged();
}
void Catalog::launch(const QString& key) {
    if (!m_indices.contains(key)) {
        Q_EMIT notice("Esta aplicación ya no está disponible.");
        return;
    }
    if (m_preview) {
        Q_EMIT notice("Vista previa de " + m_entries[m_indices[key]].name);
        return;
    }
    // Only a visible desktop ID can reach GIO. Never evaluate search text or desktop Exec as shell.
    auto app = g_desktop_app_info_new(key.toUtf8().constData());
    GError* err = nullptr;
    bool ok = app && g_app_info_should_show(G_APP_INFO(app)) &&
              g_app_info_launch(G_APP_INFO(app), nullptr, nullptr, &err);
    if (app)
        g_object_unref(app);
    if (!ok)
        Q_EMIT notice(err ? str(err->message) : "No se encontró la aplicación. Abre el menú de nuevo.");
    if (err)
        g_error_free(err);
    if (ok)
        Q_EMIT activated();
}
void Catalog::staticFallback() {
    if (!m_gpu)
        return;
    m_gpu = false;
    Q_EMIT gpuChanged();
}
void Catalog::sample() {
    QVariantMap m;
    qint64 total = 0, free = 0;
    for (auto& line : readData("/proc/meminfo").split('\n')) {
        if (line.startsWith("MemTotal:"))
            total = line.simplified().split(' ').value(1).toLongLong() * 1024;
        if (line.startsWith("MemAvailable:"))
            free = line.simplified().split(' ').value(1).toLongLong() * 1024;
    }
    QStorageInfo fs("/");
    auto addMeter = [&](const QString& key, qint64 size, qint64 avail) {
        const bool valid = size > 0 && avail >= 0 && avail <= size;
        m[key] = valid ? qBound(0, qRound(100.0 * (size - avail) / size), 100) : -1;
        auto fmt = [](qint64 n) { return QString::number(n / 1073741824., 'f', 1); };
        m[key + "Text"] = valid ? fmt(size - avail) + " / " + fmt(size) + " GiB" : "Sin datos";
    };
    addMeter("ram", total, free);
    addMeter("disk", fs.bytesTotal(), fs.bytesAvailable());
    m["battery"] = -1;
    m["plugged"] = false;
    m["charging"] = false;
    QDir power("/sys/class/power_supply");
    for (auto& dev : power.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        const auto base = power.filePath(dev) + "/";
        const auto kind = readData(base + "type").trimmed();
        if (kind == "Battery" && readData(base + "scope").trimmed() != "Device") {
            bool ok;
            int cap = readData(base + "capacity").trimmed().toInt(&ok);
            if (ok && cap >= 0 && cap <= 100)
                m["battery"] = cap;
            auto status = readData(base + "status").trimmed();
            if (status == "Charging")
                m["charging"] = true;
            if (status == "Charging" || status == "Full" || status == "Not charging")
                m["plugged"] = true;
        } else if (kind == "Mains" && readData(base + "online").trimmed() == "1")
            m["plugged"] = true;
    }
    if (m_meters != m) {
        m_meters = m;
        Q_EMIT metersChanged();
    }
}
