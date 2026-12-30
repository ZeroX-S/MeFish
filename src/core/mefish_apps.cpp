#include "mefish_apps.h"
#include "mefish_config.h"

#include <QDate>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImageReader>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QPainter>
#include <QPainterPath>
#include <QProcess>
#include <QRegularExpression>
#include <QTextStream>
#include <QUrl>
#include <algorithm>

static MeFishApps *g_appsInstance = nullptr;

static const QStringList kDefaultRoleOrder = {
    QStringLiteral("telephony"), QStringLiteral("contacts"), QStringLiteral("search"),
    QStringLiteral("browser"), QStringLiteral("conversation"), QStringLiteral("email"),
    QStringLiteral("calendar"), QStringLiteral("clock"), QStringLiteral("camera"),
    QStringLiteral("gallery"), QStringLiteral("music"), QStringLiteral("videos"),
    QStringLiteral("maps"), QStringLiteral("store"), QStringLiteral("facebook"),
    QStringLiteral("twitter"), QStringLiteral("settings"), QStringLiteral("calculator"),
    QStringLiteral("documents"), QStringLiteral("rss"), QStringLiteral("notes"),
    QStringLiteral("youtube"), QStringLiteral("skype")
};

static QHash<QString, QString> roleArtTable() {
    static const QHash<QString, QString> m = {
        {QStringLiteral("telephony"), QStringLiteral("n9_app_telephony.png")},
        {QStringLiteral("contacts"), QStringLiteral("n9_app_contacts.png")},
        {QStringLiteral("search"), QStringLiteral("n9_app_search.png")},
        {QStringLiteral("browser"), QStringLiteral("n9_app_browser.png")},
        {QStringLiteral("conversation"), QStringLiteral("n9_app_conversation.png")},
        {QStringLiteral("email"), QStringLiteral("n9_app_email.png")},
        {QStringLiteral("calendar"), QStringLiteral("n9_app_calendar.png")},
        {QStringLiteral("clock"), QStringLiteral("n9_app_clock.png")},
        {QStringLiteral("camera"), QStringLiteral("n9_app_camera.png")},
        {QStringLiteral("gallery"), QStringLiteral("n9_app_gallery.png")},
        {QStringLiteral("music"), QStringLiteral("n9_app_music.png")},
        {QStringLiteral("videos"), QStringLiteral("n9_app_videos_tv.png")},
        {QStringLiteral("maps"), QStringLiteral("n9_app_maps.png")},
        {QStringLiteral("store"), QStringLiteral("n9_app_store.png")},
        {QStringLiteral("facebook"), QStringLiteral("n9_app_facebook.png")},
        {QStringLiteral("twitter"), QStringLiteral("n9_app_twitter.png")},
        {QStringLiteral("settings"), QStringLiteral("n9_app_settings.png")},
        {QStringLiteral("calculator"), QStringLiteral("n9_app_calculator.png")},
        {QStringLiteral("documents"), QStringLiteral("n9_app_documents.png")},
        {QStringLiteral("notes"), QStringLiteral("n9_app_notes.png")},
        {QStringLiteral("youtube"), QStringLiteral("n9_app_youtube.png")},
        {QStringLiteral("skype"), QStringLiteral("n9_app_skype.png")},
        {QStringLiteral("firefox"), QStringLiteral("n9_app_firefox.png")},
        {QStringLiteral("rss"), QStringLiteral("n9_app_rss.png")},
        {QStringLiteral("drive"), QStringLiteral("n9_app_drive.png")},
        {QStringLiteral("guide"), QStringLiteral("n9_app_user_guide.png")},
        {QStringLiteral("accounts"), QStringLiteral("n9_app_accounts.png")}
    };
    return m;
}

static QHash<QString, QString> roleDefaultLabelTable() {
    static const QHash<QString, QString> m = {
        {QStringLiteral("telephony"), QStringLiteral("Phone")},
        {QStringLiteral("contacts"), QStringLiteral("Contacts")},
        {QStringLiteral("search"), QStringLiteral("Search")},
        {QStringLiteral("browser"), QStringLiteral("Web")},
        {QStringLiteral("conversation"), QStringLiteral("Messages")},
        {QStringLiteral("email"), QStringLiteral("Mail")},
        {QStringLiteral("calendar"), QStringLiteral("Calendar")},
        {QStringLiteral("clock"), QStringLiteral("Clock")},
        {QStringLiteral("camera"), QStringLiteral("Camera")},
        {QStringLiteral("gallery"), QStringLiteral("Gallery")},
        {QStringLiteral("music"), QStringLiteral("Music")},
        {QStringLiteral("videos"), QStringLiteral("Video")},
        {QStringLiteral("maps"), QStringLiteral("Maps")},
        {QStringLiteral("store"), QStringLiteral("Store")},
        {QStringLiteral("settings"), QStringLiteral("Settings")},
        {QStringLiteral("calculator"), QStringLiteral("Calculator")},
        {QStringLiteral("documents"), QStringLiteral("Documents")},
        {QStringLiteral("notes"), QStringLiteral("Notes")},
        {QStringLiteral("rss"), QStringLiteral("Feeds")},
        {QStringLiteral("youtube"), QStringLiteral("YouTube")},
        {QStringLiteral("firefox"), QStringLiteral("Firefox")}
    };
    return m;
}

static QHash<QString, QString> roleZhLabelTable() {
    static const QHash<QString, QString> m = {
        {QStringLiteral("telephony"), QStringLiteral("电话")},
        {QStringLiteral("contacts"), QStringLiteral("通讯录")},
        {QStringLiteral("search"), QStringLiteral("搜索")},
        {QStringLiteral("browser"), QStringLiteral("浏览器")},
        {QStringLiteral("conversation"), QStringLiteral("信息")},
        {QStringLiteral("email"), QStringLiteral("邮件")},
        {QStringLiteral("calendar"), QStringLiteral("日历")},
        {QStringLiteral("clock"), QStringLiteral("时钟")},
        {QStringLiteral("camera"), QStringLiteral("相机")},
        {QStringLiteral("gallery"), QStringLiteral("图库")},
        {QStringLiteral("music"), QStringLiteral("媒体")},
        {QStringLiteral("videos"), QStringLiteral("视频")},
        {QStringLiteral("maps"), QStringLiteral("地图")},
        {QStringLiteral("store"), QStringLiteral("应用商店")},
        {QStringLiteral("settings"), QStringLiteral("设置")},
        {QStringLiteral("calculator"), QStringLiteral("计算器")},
        {QStringLiteral("documents"), QStringLiteral("文档")},
        {QStringLiteral("notes"), QStringLiteral("便签")},
        {QStringLiteral("rss"), QStringLiteral("订阅")},
        {QStringLiteral("accounts"), QStringLiteral("账户")},
        {QStringLiteral("guide"), QStringLiteral("用户指南")}
    };
    return m;
}

MeFishApps *MeFishApps::instance() {
    if (!g_appsInstance) {
        g_appsInstance = new MeFishApps(MeFishConfig::instance());
    }
    return g_appsInstance;
}

MeFishApps::MeFishApps(MeFishConfig *config, QObject *parent)
    : QObject(parent), m_config(config ? config : MeFishConfig::instance()) {
    if (!g_appsInstance) g_appsInstance = this;

    m_rescanTimer.setSingleShot(true);
    m_rescanTimer.setInterval(400);
    connect(&m_rescanTimer, &QTimer::timeout, this, &MeFishApps::reload);

    const QStringList watchDirs = {
        QStringLiteral("/usr/share/applications"),
        QDir::homePath() + QStringLiteral("/.local/share/applications")
    };
    for (const QString &d : watchDirs) {
        if (QDir(d).exists()) m_watcher.addPath(d);
    }
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this]() {
        m_rescanTimer.start();
    });
    connect(m_config, &MeFishConfig::iconsChanged, this, &MeFishApps::reload);
    connect(m_config, &MeFishConfig::languageChanged, this, &MeFishApps::reload);
    connect(m_config, &MeFishConfig::demoModeChanged, this, [this]() {
        emit itemsChanged();
        emit recentsChanged();
    });
    connect(m_config, &MeFishConfig::restored, this, &MeFishApps::reload);

    reload();
}

QString MeFishApps::n9RoleFor(const QString &desktopId, const QString &exec, const QString &name) const {
    const QString id = desktopId.toLower();
    const QString ex = exec.toLower();
    const QString nm = name.toLower();
    if (id == QStringLiteral("voicecall-ui") || id == QStringLiteral("jolla-phone")) return QStringLiteral("telephony");
    if (id == QStringLiteral("jolla-contacts")) return QStringLiteral("contacts");
    if (id == QStringLiteral("sailfish-browser")) return QStringLiteral("browser");
    if (id == QStringLiteral("jolla-messages")) return QStringLiteral("conversation");
    if (id == QStringLiteral("jolla-email")) return QStringLiteral("email");
    if (id == QStringLiteral("jolla-calendar")) return QStringLiteral("calendar");
    if (id == QStringLiteral("jolla-clock")) return QStringLiteral("clock");
    if (id == QStringLiteral("jolla-camera")) return QStringLiteral("camera");
    if (id == QStringLiteral("jolla-gallery")) return QStringLiteral("gallery");
    if (id == QStringLiteral("jolla-mediaplayer")) return QStringLiteral("music");
    if (id == QStringLiteral("jolla-settings")) return QStringLiteral("settings");
    if (id == QStringLiteral("jolla-calculator")) return QStringLiteral("calculator");
    if (id == QStringLiteral("jolla-notes")) return QStringLiteral("notes");
    if (id == QStringLiteral("store-client") || id == QStringLiteral("harbour-storeman") || id == QStringLiteral("openrepos-chum-gui")) return QStringLiteral("store");
    if (id == QStringLiteral("sailfish-office") || id == QStringLiteral("sailfish-filemanager")) return QStringLiteral("documents");
    if (id == QStringLiteral("sailfish-maps") || id.contains(QStringLiteral("osmscout")) || id.contains(QStringLiteral("pure-maps"))) return QStringLiteral("maps");
    if (id.contains(QStringLiteral("firefox"))) return QStringLiteral("firefox");
    if (id.contains(QStringLiteral("youtube")) || ex.contains(QStringLiteral("youtube"))) return QStringLiteral("youtube");
    if (nm == QStringLiteral("videos") || id.contains(QStringLiteral("video"))) return QStringLiteral("videos");
    return QString();
}

QString MeFishApps::n9ArtForRole(const QString &role) const {
    if (role == QStringLiteral("calendar")) {
        int day = QDate::currentDate().day();
        QString fn = QStringLiteral("n9_app_calendar_%1.png").arg(day, 2, 10, QLatin1Char('0'));
        if (QFileInfo::exists(m_config->assetsDir() + QStringLiteral("/art/") + fn)) {
            return fn;
        }
    }
    return roleArtTable().value(role);
}

void MeFishApps::scanDesktopFiles() {
    m_installed.clear();

    const bool wantZh = m_config->isZh();
    const QString langFull = wantZh ? QStringLiteral("zh_CN") : QStringLiteral("en_US");
    const QString langShort = wantZh ? QStringLiteral("zh") : QStringLiteral("en");

    const QStringList dirs = {
        QStringLiteral("/usr/share/applications"),
        QDir::homePath() + QStringLiteral("/.local/share/applications")
    };

    QSet<QString> claimedRoles;
    const bool useN9 = (m_config->iconStyle() == QStringLiteral("n9"));

    for (const QString &dirPath : dirs) {
        QDir dir(dirPath);
        if (!dir.exists()) continue;
        const QFileInfoList files = dir.entryInfoList({QStringLiteral("*.desktop")}, QDir::Files, QDir::Name);
        for (const QFileInfo &fi : files) {
            QFile f(fi.absoluteFilePath());
            if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) continue;

            bool inMain = false;
            QString type, name, nameLocFull, nameLocShort, exec, icon, apkdPkg;
            bool noDisplay = false, hidden = false;

            QTextStream ts(&f);
            ts.setCodec("UTF-8");
            while (!ts.atEnd()) {
                QString line = ts.readLine().trimmed();
                if (line.isEmpty() || line.startsWith(QLatin1Char('#'))) continue;
                if (line.startsWith(QLatin1Char('['))) {
                    inMain = (line == QStringLiteral("[Desktop Entry]"));
                    continue;
                }
                if (!inMain) continue;
                int eq = line.indexOf(QLatin1Char('='));
                if (eq <= 0) continue;
                QString k = line.left(eq).trimmed();
                QString v = line.mid(eq + 1).trimmed();

                if (k == QStringLiteral("Type")) type = v;
                else if (k == QStringLiteral("Name")) name = v;
                else if (k == QStringLiteral("Name[") + langFull + QLatin1Char(']')) nameLocFull = v;
                else if (k == QStringLiteral("Name[") + langShort + QLatin1Char(']')) nameLocShort = v;
                else if (k == QStringLiteral("Exec")) exec = v;
                else if (k == QStringLiteral("Icon")) icon = v;
                else if (k == QStringLiteral("NoDisplay")) noDisplay = (v.compare(QStringLiteral("true"), Qt::CaseInsensitive) == 0);
                else if (k == QStringLiteral("Hidden")) hidden = (v.compare(QStringLiteral("true"), Qt::CaseInsensitive) == 0);
                else if (k == QStringLiteral("X-apkd-packageName")) apkdPkg = v;
            }

            if (type != QStringLiteral("Application") || noDisplay || hidden || exec.isEmpty()) continue;

            const QString key = fi.fileName();
            const QString id = fi.completeBaseName();
            // Skip internal helpers
            if (id == QStringLiteral("jolla-camera-lockscreen") || id == QStringLiteral("jolla-camera-viewfinder") ||
                id == QStringLiteral("jolla-startupwizard") || id == QStringLiteral("sailfish-captiveportal") ||
                id == QStringLiteral("sailfish-installationhandler") || id == QStringLiteral("new-mail")) {
                continue;
            }

            QString displayName = !nameLocFull.isEmpty() ? nameLocFull : (!nameLocShort.isEmpty() ? nameLocShort : name);
            if (displayName.isEmpty()) displayName = id;

            QString role = n9RoleFor(id, exec, name);
            if (!role.isEmpty()) {
                if (claimedRoles.contains(role)) role.clear();
                else claimedRoles.insert(role);
            }

            MeFishAppEntry e;
            e.key = key;
            e.desktopPath = fi.absoluteFilePath();
            e.desktopId = id;
            e.origLabel = displayName;
            e.exec = exec;
            e.iconName = icon;
            e.role = role;
            e.androidPkg = apkdPkg;
            // User-installed apps (SailDroid user desktop entries or harbour apps) are marked removable
            e.removable = dirPath.startsWith(QDir::homePath()) || id.startsWith(QStringLiteral("harbour-"));

            if (m_renames.contains(key) && !m_renames.value(key).isEmpty()) {
                e.label = m_renames.value(key);
            } else if (langShort == QStringLiteral("zh") && m_systemTitles.contains(key) && !m_systemTitles.value(key).isEmpty()) {
                e.origLabel = m_systemTitles.value(key);
                e.label = e.origLabel;
            } else if (langShort == QStringLiteral("zh") && !role.isEmpty() && roleZhLabelTable().contains(role) &&
                       id != QStringLiteral("sailfish-filemanager")) {
                e.label = roleZhLabelTable().value(role);
            } else if (langShort == QStringLiteral("zh") && id == QStringLiteral("sailfish-filemanager")) {
                e.label = QStringLiteral("文件");
            } else if (useN9 && !role.isEmpty() && langShort == QStringLiteral("en") && roleDefaultLabelTable().contains(role)) {
                e.label = roleDefaultLabelTable().value(role);
            } else if (m_systemTitles.contains(key) && !m_systemTitles.value(key).isEmpty()) {
                e.label = m_systemTitles.value(key);
            } else {
                e.label = displayName;
            }

            e.tint = m_tintCache.value(key, QColor(42, 62, 84));
            m_installed.insert(key, e);
        }
    }

    // Add virtual N9 Search entry (identical to Project-AmiiGo's N9Search app)
    MeFishAppEntry search;
    search.key = QStringLiteral("mefish:search");
    search.desktopId = QStringLiteral("mefish-search");
    search.origLabel = (langShort == QStringLiteral("zh")) ? QStringLiteral("搜索") : QStringLiteral("Search");
    search.label = m_renames.value(search.key, search.origLabel);
    search.role = QStringLiteral("search");
    search.isSearch = true;
    search.removable = false;
    search.tint = QColor(44, 124, 194);
    m_installed.insert(search.key, search);
}

void MeFishApps::loadLayout() {
    m_hidden.clear();
    m_renames.clear();
    m_folders.clear();
    m_order.clear();
    m_recents.clear();

    QFile f(m_config->configDir() + QStringLiteral("/layout.json"));
    if (!f.open(QIODevice::ReadOnly)) return;
    QJsonObject o = QJsonDocument::fromJson(f.readAll()).object();

    for (const QJsonValue &v : o.value(QStringLiteral("hidden")).toArray()) {
        m_hidden.insert(v.toString());
    }
    QJsonObject ren = o.value(QStringLiteral("renames")).toObject();
    for (auto it = ren.begin(); it != ren.end(); ++it) {
        if (!it.value().toString().isEmpty()) m_renames.insert(it.key(), it.value().toString());
    }
    QJsonObject folds = o.value(QStringLiteral("folders")).toObject();
    for (auto it = folds.begin(); it != folds.end(); ++it) {
        QJsonObject fo = it.value().toObject();
        MeFishFolder fld;
        fld.id = it.key();
        fld.name = fo.value(QStringLiteral("name")).toString(QStringLiteral("Folder"));
        for (const QJsonValue &ak : fo.value(QStringLiteral("apps")).toArray()) {
            fld.appKeys.append(ak.toString());
        }
        m_folders.insert(fld.id, fld);
    }
    for (const QJsonValue &v : o.value(QStringLiteral("order")).toArray()) {
        QString s = v.toString();
        if (s.startsWith(QStringLiteral("f:"))) {
            m_order.append({true, s.mid(2)});
        } else if (s.startsWith(QStringLiteral("a:"))) {
            m_order.append({false, s.mid(2)});
        }
    }
    for (const QJsonValue &v : o.value(QStringLiteral("recents")).toArray()) {
        m_recents.append(v.toString());
    }
}

void MeFishApps::saveLayout() const {
    if (m_config->demoMode()) return;
    QJsonObject o;
    QJsonArray hid;
    for (const QString &k : m_hidden) hid.append(k);
    o.insert(QStringLiteral("hidden"), hid);

    QJsonObject ren;
    for (auto it = m_renames.begin(); it != m_renames.end(); ++it) {
        ren.insert(it.key(), it.value());
    }
    o.insert(QStringLiteral("renames"), ren);

    QJsonObject folds;
    for (auto it = m_folders.begin(); it != m_folders.end(); ++it) {
        QJsonObject fo;
        fo.insert(QStringLiteral("name"), it.value().name);
        QJsonArray arr;
        for (const QString &ak : it.value().appKeys) arr.append(ak);
        fo.insert(QStringLiteral("apps"), arr);
        folds.insert(it.key(), fo);
    }
    o.insert(QStringLiteral("folders"), folds);

    QJsonArray ord;
    for (const auto &it : m_order) {
        ord.append((it.isFolder ? QStringLiteral("f:") : QStringLiteral("a:")) + it.key);
    }
    o.insert(QStringLiteral("order"), ord);

    QJsonArray rec;
    for (const QString &r : m_recents) rec.append(r);
    o.insert(QStringLiteral("recents"), rec);

    const QString dst = m_config->configDir() + QStringLiteral("/layout.json");
    const QString tmp = dst + QStringLiteral(".tmp");
    QFile f(tmp);
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.write(QJsonDocument(o).toJson(QJsonDocument::Indented));
        f.close();
        QFile::remove(dst);
        QFile::rename(tmp, dst);
    }
}

void MeFishApps::applyOrder() {
    QSet<QString> placedApps;
    QSet<QString> placedFolders;
    QVector<MeFishLauncherItem> clean;

    // Clean folder apps first (drop uninstalled/hidden)
    for (auto it = m_folders.begin(); it != m_folders.end(); ++it) {
        QStringList valid;
        for (const QString &ak : it.value().appKeys) {
            if (m_installed.contains(ak) && !m_hidden.contains(ak) && !placedApps.contains(ak)) {
                valid.append(ak);
                placedApps.insert(ak);
            }
        }
        it.value().appKeys = valid;
    }

    if (!m_order.isEmpty()) {
        for (const auto &it : m_order) {
            if (it.isFolder) {
                if (m_folders.contains(it.key) && !placedFolders.contains(it.key)) {
                    clean.append(it);
                    placedFolders.insert(it.key);
                }
            } else {
                if (m_installed.contains(it.key) && !m_hidden.contains(it.key) && !placedApps.contains(it.key)) {
                    clean.append(it);
                    placedApps.insert(it.key);
                }
            }
        }
        // Any remaining folders
        for (auto it = m_folders.begin(); it != m_folders.end(); ++it) {
            if (!placedFolders.contains(it.key())) {
                clean.append({true, it.key()});
                placedFolders.insert(it.key());
            }
        }
    }

    // Collect unplaced visible apps
    QList<MeFishAppEntry> unplaced;
    for (auto it = m_installed.begin(); it != m_installed.end(); ++it) {
        if (!m_hidden.contains(it.key()) && !placedApps.contains(it.key())) {
            unplaced.append(it.value());
        }
    }

    auto roleRank = [](const MeFishAppEntry &e) {
        if (e.role.isEmpty()) return 9999;
        int idx = kDefaultRoleOrder.indexOf(e.role);
        return idx >= 0 ? idx : 9999;
    };
    std::sort(unplaced.begin(), unplaced.end(), [&](const MeFishAppEntry &a, const MeFishAppEntry &b) {
        int ra = roleRank(a), rb = roleRank(b);
        if (ra != rb) return ra < rb;
        return a.label.toLower() < b.label.toLower();
    });

    for (const auto &e : unplaced) {
        clean.append({false, e.key});
    }

    m_order = clean;
    // Prune recents to installed
    QStringList validRecents;
    for (const QString &rk : m_recents) {
        if (m_installed.contains(rk) && !validRecents.contains(rk)) validRecents.append(rk);
    }
    m_recents = validRecents;
}

void MeFishApps::reload() {
    loadLayout();
    scanDesktopFiles();
    applyOrder();
    emit itemsChanged();
    emit recentsChanged();
}

QVariantMap MeFishApps::entryToMap(const MeFishAppEntry &e) const {
    QVariantMap m;
    m.insert(QStringLiteral("type"), QStringLiteral("app"));
    m.insert(QStringLiteral("key"), e.key);
    m.insert(QStringLiteral("desktopId"), e.desktopId);
    m.insert(QStringLiteral("desktopPath"), e.desktopPath);
    m.insert(QStringLiteral("label"), e.label);
    m.insert(QStringLiteral("origLabel"), e.origLabel);
    m.insert(QStringLiteral("role"), e.role);
    m.insert(QStringLiteral("removable"), e.removable);
    m.insert(QStringLiteral("isSearch"), e.isSearch);
    m.insert(QStringLiteral("androidPkg"), e.androidPkg);
    m.insert(QStringLiteral("tint"), e.tint.name());
    if (e.isDemo && !e.demoArt.isEmpty()) {
        m.insert(QStringLiteral("iconUrl"), m_config->artUrl(e.demoArt));
    } else {
        m.insert(QStringLiteral("iconUrl"),
                 QStringLiteral("image://mefish-icon/%1/%2/%3/%4")
                     .arg(m_config->iconRevision())
                     .arg(m_config->iconStyle(), m_config->iconShape(),
                          QString::fromLatin1(QUrl::toPercentEncoding(e.key))));
    }
    return m;
}

QVariantList MeFishApps::buildDemoItems() const {
    QVariantList out;
    const QHash<QString, QString> arts = roleArtTable();
    const QHash<QString, QString> names = roleDefaultLabelTable();
    for (const QString &role : kDefaultRoleOrder) {
        MeFishAppEntry e;
        e.key = QStringLiteral("demo:") + role;
        e.desktopId = role;
        e.role = role;
        e.label = names.value(role, role);
        e.origLabel = e.label;
        e.isSearch = (role == QStringLiteral("search"));
        e.isDemo = true;
        e.demoArt = (role == QStringLiteral("calendar")) ? n9ArtForRole(role) : arts.value(role);
        e.tint = QColor(42, 92, 146);
        if (!e.demoArt.isEmpty()) out.append(entryToMap(e));
    }
    // Extras folder (exact Demo.kt match)
    QVariantList extraApps;
    const QList<QPair<QString, QString>> extras = {
        {QStringLiteral("drive"), QStringLiteral("Drive")},
        {QStringLiteral("firefox"), QStringLiteral("Firefox")},
        {QStringLiteral("guide"), QStringLiteral("User guide")},
        {QStringLiteral("accounts"), QStringLiteral("Accounts")}
    };
    for (const auto &p : extras) {
        MeFishAppEntry e;
        e.key = QStringLiteral("demo:") + p.first;
        e.role = p.first;
        e.label = p.second;
        e.isDemo = true;
        e.demoArt = arts.value(p.first);
        extraApps.append(entryToMap(e));
    }
    QVariantMap fld;
    fld.insert(QStringLiteral("type"), QStringLiteral("folder"));
    fld.insert(QStringLiteral("key"), QStringLiteral("f:demo-extras"));
    fld.insert(QStringLiteral("folderId"), QStringLiteral("demo-extras"));
    fld.insert(QStringLiteral("label"), QStringLiteral("Extras"));
    fld.insert(QStringLiteral("removable"), false);
    fld.insert(QStringLiteral("apps"), extraApps);
    out.append(fld);
    return out;
}

QVariantList MeFishApps::buildDemoRecents() const {
    QVariantList out;
    const QStringList roles = {
        QStringLiteral("music"), QStringLiteral("maps"), QStringLiteral("conversation"),
        QStringLiteral("calendar"), QStringLiteral("gallery"), QStringLiteral("browser")
    };
    const QHash<QString, QColor> tints = {
        {QStringLiteral("music"), QColor(204, 82, 42)},
        {QStringLiteral("maps"), QColor(56, 142, 82)},
        {QStringLiteral("conversation"), QColor(68, 152, 48)},
        {QStringLiteral("calendar"), QColor(48, 118, 198)},
        {QStringLiteral("gallery"), QColor(148, 66, 168)},
        {QStringLiteral("browser"), QColor(36, 122, 188)}
    };
    const QHash<QString, QString> arts = roleArtTable();
    const QHash<QString, QString> names = roleDefaultLabelTable();
    for (const QString &role : roles) {
        MeFishAppEntry e;
        e.key = QStringLiteral("demo:") + role;
        e.role = role;
        e.label = names.value(role, role);
        e.isDemo = true;
        e.demoArt = (role == QStringLiteral("calendar")) ? n9ArtForRole(role) : arts.value(role);
        e.tint = tints.value(role, QColor(48, 64, 82));
        out.append(entryToMap(e));
    }
    return out;
}

QVariantList MeFishApps::items() const {
    if (m_config->demoMode()) return buildDemoItems();
    QVariantList out;
    for (const auto &it : m_order) {
        if (it.isFolder) {
            const MeFishFolder f = m_folders.value(it.key);
            QVariantMap fm;
            fm.insert(QStringLiteral("type"), QStringLiteral("folder"));
            fm.insert(QStringLiteral("key"), QStringLiteral("f:") + f.id);
            fm.insert(QStringLiteral("folderId"), f.id);
            fm.insert(QStringLiteral("label"), f.name);
            fm.insert(QStringLiteral("removable"), f.appKeys.isEmpty());
            QVariantList fapps;
            for (const QString &ak : f.appKeys) {
                if (m_installed.contains(ak)) fapps.append(entryToMap(m_installed.value(ak)));
            }
            fm.insert(QStringLiteral("apps"), fapps);
            out.append(fm);
        } else if (m_installed.contains(it.key)) {
            out.append(entryToMap(m_installed.value(it.key)));
        }
    }
    return out;
}

QVariantList MeFishApps::allApps() const {
    QVariantList out;
    for (const auto &it : m_order) {
        if (it.isFolder) {
            const MeFishFolder f = m_folders.value(it.key);
            for (const QString &ak : f.appKeys) {
                if (m_installed.contains(ak)) out.append(entryToMap(m_installed.value(ak)));
            }
        } else if (m_installed.contains(it.key)) {
            out.append(entryToMap(m_installed.value(it.key)));
        }
    }
    return out;
}

QVariantList MeFishApps::installedApps() const {
    QList<MeFishAppEntry> list = m_installed.values();
    std::sort(list.begin(), list.end(), [](const MeFishAppEntry &a, const MeFishAppEntry &b) {
        return a.label.toLower() < b.label.toLower();
    });
    QVariantList out;
    for (const auto &e : list) {
        if (e.isSearch) continue;
        QVariantMap m = entryToMap(e);
        m.insert(QStringLiteral("hidden"), m_hidden.contains(e.key));
        out.append(m);
    }
    return out;
}

QVariantList MeFishApps::recentApps() const {
    if (m_config->demoMode()) return buildDemoRecents();
    QVariantList out;
    for (const QString &k : m_recents) {
        if (m_installed.contains(k)) out.append(entryToMap(m_installed.value(k)));
    }
    return out;
}

int MeFishApps::hiddenCount() const {
    int n = 0;
    for (const QString &k : m_hidden) {
        if (m_installed.contains(k)) ++n;
    }
    return n;
}

int MeFishApps::renamedCount() const {
    int n = 0;
    for (auto it = m_renames.begin(); it != m_renames.end(); ++it) {
        if (m_installed.contains(it.key()) && !it.value().isEmpty()) ++n;
    }
    return n;
}

QVariantList MeFishApps::searchApps(const QString &query) const {
    const QString q = query.trimmed().toLower();
    QList<QPair<int, MeFishAppEntry>> matches;
    for (auto it = m_installed.begin(); it != m_installed.end(); ++it) {
        const MeFishAppEntry &e = it.value();
        if (e.isSearch || m_hidden.contains(e.key)) continue;
        const QString lbl = e.label.toLower();
        const QString orig = e.origLabel.toLower();
        if (q.isEmpty()) {
            matches.append({0, e});
        } else if (lbl.startsWith(q) || orig.startsWith(q)) {
            matches.append({0, e});
        } else {
            const QStringList words = lbl.split(QRegularExpression(QStringLiteral("[\\s\\-\\.]+")), QString::SkipEmptyParts);
            bool wordStart = false;
            for (const QString &w : words) {
                if (w.startsWith(q)) { wordStart = true; break; }
            }
            if (wordStart) matches.append({1, e});
            else if (lbl.contains(q) || orig.contains(q) || e.desktopId.toLower().contains(q)) matches.append({2, e});
        }
    }
    std::sort(matches.begin(), matches.end(), [](const QPair<int, MeFishAppEntry> &a, const QPair<int, MeFishAppEntry> &b) {
        if (a.first != b.first) return a.first < b.first;
        return a.second.label.toLower() < b.second.label.toLower();
    });
    QVariantList out;
    const int limit = qMin(matches.size(), 60);
    for (int i = 0; i < limit; ++i) {
        out.append(entryToMap(matches[i].second));
    }
    return out;
}

static QStringList splitExecLine(const QString &rawExec) {
    QStringList args;
    QString cur;
    bool inSingle = false, inDouble = false;
    for (int i = 0; i < rawExec.size(); ++i) {
        QChar ch = rawExec[i];
        if (ch == QLatin1Char('\'') && !inDouble) { inSingle = !inSingle; continue; }
        if (ch == QLatin1Char('"') && !inSingle) { inDouble = !inDouble; continue; }
        if (ch.isSpace() && !inSingle && !inDouble) {
            if (!cur.isEmpty()) { args.append(cur); cur.clear(); }
        } else {
            cur.append(ch);
        }
    }
    if (!cur.isEmpty()) args.append(cur);
    // Strip Freedesktop field codes (%u, %U, %f, %F, %i, %c, %k)
    QStringList cleaned;
    for (const QString &a : args) {
        if (a == QStringLiteral("%u") || a == QStringLiteral("%U") ||
            a == QStringLiteral("%f") || a == QStringLiteral("%F") ||
            a == QStringLiteral("%i") || a == QStringLiteral("%c") ||
            a == QStringLiteral("%k")) continue;
        cleaned.append(a);
    }
    return cleaned;
}

bool MeFishApps::launchApp(const QString &key) {
    if (key == QStringLiteral("mefish:search") || key == QStringLiteral("demo:search")) {
        emit searchRequested();
        return true;
    }
    if (key.startsWith(QStringLiteral("demo:"))) {
        return false;
    }
    if (!m_installed.contains(key)) return false;
    const MeFishAppEntry e = m_installed.value(key);
    const QStringList argv = splitExecLine(e.exec);
    if (argv.isEmpty()) return false;

    const QString prog = argv.first();
    const QStringList args = argv.mid(1);
    bool ok = QProcess::startDetached(prog, args, QDir::homePath());
    if (ok) noteOpened(key);
    return ok;
}

void MeFishApps::launchCalendar() {
    if (m_installed.contains(QStringLiteral("jolla-calendar.desktop"))) {
        launchApp(QStringLiteral("jolla-calendar.desktop"));
    }
}

void MeFishApps::syncSystemTitles(const QVariantMap &titles) {
    bool changed = false;
    const bool isZh = m_config && m_config->isZh();
    for (auto it = titles.begin(); it != titles.end(); ++it) {
        QString k = QFileInfo(it.key()).fileName();
        const QString t = it.value().toString().trimmed();
        if (k.isEmpty() || t.isEmpty()) continue;
        if (m_systemTitles.value(k) != t) {
            m_systemTitles.insert(k, t);
        }
        if (m_installed.contains(k) && !m_renames.contains(k)) {
            MeFishAppEntry &e = m_installed[k];
            // Only adopt system translator title when in Chinese or when we aren't overriding with English N9 short label
            const bool keepEnN9 = !isZh && m_config && m_config->iconStyle() == QStringLiteral("n9")
                                  && !e.role.isEmpty() && roleDefaultLabelTable().contains(e.role);
            if (!keepEnN9 && e.label != t) {
                e.origLabel = t;
                e.label = t;
                changed = true;
            }
        }
    }
    if (changed) {
        emit itemsChanged();
        emit recentsChanged();
    }
}

void MeFishApps::launchWebSearch(const QString &query) {
    const QString encoded = QString::fromLatin1(QUrl::toPercentEncoding(query));
    openUrl(QStringLiteral("https://www.google.com/search?q=") + encoded);
}

void MeFishApps::openUrl(const QString &url) {
    if (url.isEmpty()) return;
    QProcess::startDetached(QStringLiteral("xdg-open"), {url});
}

void MeFishApps::uninstallApp(const QString &key) {
    if (!m_installed.contains(key)) return;
    const MeFishAppEntry e = m_installed.value(key);
    if (!e.removable) return;
    emit uninstallRequested(e.key, e.label, e.desktopId, e.androidPkg);
}

bool MeFishApps::executeUninstall(const QString &key) {
    if (!m_installed.contains(key)) return false;
    const MeFishAppEntry e = m_installed.value(key);
    if (!e.removable) return false;
    // 1. User-local .desktop shortcut or SailDroid Android app
    if (!e.androidPkg.isEmpty()) {
        if (QFileInfo::exists(QStringLiteral("/usr/bin/saildroid"))) {
            QProcess::startDetached(QStringLiteral("/usr/bin/saildroid"), {QStringLiteral("uninstall"), e.androidPkg});
            return true;
        }
        if (QFileInfo::exists(QStringLiteral("/usr/bin/apkd-uninstall"))) {
            QProcess::startDetached(QStringLiteral("/usr/bin/apkd-uninstall"), {e.androidPkg});
            return true;
        }
    }
    if (e.desktopPath.startsWith(QDir::homePath() + QStringLiteral("/.local/share/applications/"))) {
        if (QFile::remove(e.desktopPath)) {
            reload();
            return true;
        }
    }
    // 2. Harbour RPM package via PackageKit (pkcon / Sailfish Store / Settings)
    if (e.desktopId.startsWith(QStringLiteral("harbour-")) &&
        e.desktopId != QStringLiteral("harbour-mefish") &&
        QFileInfo::exists(QStringLiteral("/usr/bin/pkcon"))) {
        QProcess::startDetached(QStringLiteral("/usr/bin/pkcon"), {QStringLiteral("-y"), QStringLiteral("remove"), e.desktopId});
        return true;
    }
    if (m_installed.contains(QStringLiteral("jolla-settings.desktop"))) {
        launchApp(QStringLiteral("jolla-settings.desktop"));
    }
    return false;
}

void MeFishApps::noteOpened(const QString &key) {
    if (key.isEmpty() || key == QStringLiteral("mefish:search") || key.startsWith(QStringLiteral("demo:"))) return;
    if (!m_installed.contains(key)) return;
    if (!m_recents.contains(key)) {
        m_recents.prepend(key);
        while (m_recents.size() > 12) m_recents.removeLast();
        saveLayout();
        emit recentsChanged();
    }
}

void MeFishApps::closeRecent(const QString &key) {
    if (m_recents.removeAll(key) > 0) {
        saveLayout();
        emit recentsChanged();
    }
}

void MeFishApps::closeAllRecents() {
    if (m_recents.isEmpty()) return;
    m_recents.clear();
    saveLayout();
    emit recentsChanged();
}

QString MeFishApps::createFolder(const QString &name) {
    if (m_config->demoMode()) return QString();
    QString id = QStringLiteral("f") + QString::number(QDateTime::currentMSecsSinceEpoch(), 36);
    MeFishFolder f;
    f.id = id;
    f.name = name.trimmed().isEmpty() ? QStringLiteral("Folder") : name.trimmed();
    m_folders.insert(id, f);
    m_order.append({true, id});
    saveLayout();
    emit itemsChanged();
    return id;
}

void MeFishApps::renameFolder(const QString &folderId, const QString &name) {
    if (!m_folders.contains(folderId)) return;
    const QString trimmed = name.trimmed();
    if (trimmed.isEmpty()) return;
    m_folders[folderId].name = trimmed;
    saveLayout();
    emit itemsChanged();
}

bool MeFishApps::deleteFolder(const QString &folderId) {
    if (!m_folders.contains(folderId)) return false;
    if (!m_folders.value(folderId).appKeys.isEmpty()) return false; // N9 rule: only empty folders can be removed
    m_folders.remove(folderId);
    for (int i = 0; i < m_order.size(); ++i) {
        if (m_order[i].isFolder && m_order[i].key == folderId) {
            m_order.removeAt(i);
            break;
        }
    }
    saveLayout();
    emit itemsChanged();
    return true;
}

void MeFishApps::moveItem(int fromIdx, int toIdx) {
    if (m_config->demoMode()) return;
    if (fromIdx < 0 || fromIdx >= m_order.size() || toIdx < 0 || toIdx >= m_order.size() || fromIdx == toIdx) return;
    MeFishLauncherItem item = m_order.takeAt(fromIdx);
    m_order.insert(toIdx, item);
    saveLayout();
    emit itemsChanged();
}

void MeFishApps::moveIntoFolder(const QString &appKey, const QString &folderId) {
    if (m_config->demoMode()) return;
    if (!m_folders.contains(folderId) || !m_installed.contains(appKey)) return;
    // Remove from main grid or any other folder
    for (int i = 0; i < m_order.size(); ++i) {
        if (!m_order[i].isFolder && m_order[i].key == appKey) {
            m_order.removeAt(i);
            break;
        }
    }
    for (auto it = m_folders.begin(); it != m_folders.end(); ++it) {
        it.value().appKeys.removeAll(appKey);
    }
    m_folders[folderId].appKeys.append(appKey);
    saveLayout();
    emit itemsChanged();
}

void MeFishApps::removeFromFolder(const QString &appKey, const QString &folderId, int insertAtMain) {
    if (m_config->demoMode()) return;
    if (!m_folders.contains(folderId)) return;
    if (m_folders[folderId].appKeys.removeAll(appKey) == 0) return;
    int pos = (insertAtMain >= 0 && insertAtMain <= m_order.size()) ? insertAtMain : m_order.size();
    m_order.insert(pos, {false, appKey});
    saveLayout();
    emit itemsChanged();
}

void MeFishApps::reorderInFolder(const QString &folderId, int fromIdx, int toIdx) {
    if (m_config->demoMode() || !m_folders.contains(folderId)) return;
    QStringList &list = m_folders[folderId].appKeys;
    if (fromIdx < 0 || fromIdx >= list.size() || toIdx < 0 || toIdx >= list.size() || fromIdx == toIdx) return;
    QString k = list.takeAt(fromIdx);
    list.insert(toIdx, k);
    saveLayout();
    emit itemsChanged();
}

bool MeFishApps::isAppHidden(const QString &key) const {
    return m_hidden.contains(key);
}

void MeFishApps::setAppHidden(const QString &key, bool hidden) {
    if (hidden) m_hidden.insert(key);
    else m_hidden.remove(key);
    applyOrder();
    saveLayout();
    emit itemsChanged();
}

QString MeFishApps::customLabelFor(const QString &key) const {
    return m_renames.value(key);
}

void MeFishApps::setAppLabel(const QString &key, const QString &name) {
    QString trimmed = name.trimmed();
    if (trimmed.isEmpty()) m_renames.remove(key);
    else m_renames.insert(key, trimmed);
    if (m_installed.contains(key)) {
        m_installed[key].label = trimmed.isEmpty() ? m_installed[key].origLabel : trimmed;
    }
    saveLayout();
    emit itemsChanged();
}

QVariantMap MeFishApps::matchWindowInfo(const QString &desktopFile, const QString &title, const QString &className) const {
    QString stem = QFileInfo(desktopFile).fileName();
    if (!stem.isEmpty() && m_installed.contains(stem)) {
        return entryToMap(m_installed.value(stem));
    }
    const QString clsLow = className.toLower();
    const QString titleLow = title.toLower();
    for (auto it = m_installed.begin(); it != m_installed.end(); ++it) {
        const MeFishAppEntry &e = it.value();
        if (!clsLow.isEmpty() && (e.desktopId.toLower() == clsLow || e.androidPkg.toLower() == clsLow ||
                                  e.exec.toLower().contains(clsLow))) {
            return entryToMap(e);
        }
    }
    for (auto it = m_installed.begin(); it != m_installed.end(); ++it) {
        const MeFishAppEntry &e = it.value();
        if (!titleLow.isEmpty() && (e.label.toLower() == titleLow || e.origLabel.toLower() == titleLow)) {
            return entryToMap(e);
        }
    }
    QVariantMap fallback;
    fallback.insert(QStringLiteral("label"), title.isEmpty() ? className : title);
    fallback.insert(QStringLiteral("tint"), QStringLiteral("#2c3e50"));
    fallback.insert(QStringLiteral("iconUrl"), m_config->artUrl(QStringLiteral("n9_app_default_application.png")));
    return fallback;
}

QString MeFishApps::resolveDesktopIconPath(const QString &iconName) const {
    if (iconName.isEmpty()) return QString();
    if (iconName.startsWith(QLatin1Char('/')) && QFileInfo::exists(iconName)) return iconName;

    const QStringList exts = {QStringLiteral(".png"), QStringLiteral(".svg"), QString()};
    const QStringList roots = {
        QStringLiteral("/usr/share/themes/sailfish-default/silica/z2.0/icons"),
        QStringLiteral("/usr/share/themes/sailfish-default/silica/z1.75/icons"),
        QStringLiteral("/usr/share/themes/sailfish-default/silica/z1.5/icons"),
        QStringLiteral("/usr/share/themes/sailfish-default/silica/z1.0/icons"),
        QStringLiteral("/usr/share/icons/hicolor/172x172/apps"),
        QStringLiteral("/usr/share/icons/hicolor/256x256/apps"),
        QStringLiteral("/usr/share/icons/hicolor/128x128/apps"),
        QStringLiteral("/usr/share/icons/hicolor/108x108/apps"),
        QStringLiteral("/usr/share/icons/hicolor/86x86/apps"),
        QStringLiteral("/usr/share/icons/hicolor/512x512/apps"),
        QStringLiteral("/usr/share/icons/hicolor/scalable/apps"),
        QStringLiteral("/usr/share/pixmaps")
    };
    for (const QString &r : roots) {
        for (const QString &ext : exts) {
            QString cand = r + QLatin1Char('/') + iconName + ext;
            if (QFileInfo::exists(cand)) return cand;
        }
    }
    return QString();
}

QImage MeFishApps::shapeMask(const QString &shape, int size) const {
    if (shape == QStringLiteral("n9")) {
        QImage m(m_config->assetsDir() + QStringLiteral("/art/n9_app_folder.png"));
        if (!m.isNull()) {
            return m.scaled(size, size, Qt::IgnoreAspectRatio, Qt::SmoothTransformation)
                    .convertToFormat(QImage::Format_ARGB32_Premultiplied);
        }
    }
    QImage mask(size, size, QImage::Format_ARGB32_Premultiplied);
    mask.fill(Qt::transparent);
    QPainter p(&mask);
    p.setRenderHint(QPainter::Antialiasing, true);
    p.setBrush(Qt::black);
    p.setPen(Qt::NoPen);
    const qreal ins = size / 80.0;
    const QRectF r(ins, ins, size - 2.0 * ins, size - 2.0 * ins);
    if (shape == QStringLiteral("circle")) {
        p.drawEllipse(r);
    } else if (shape == QStringLiteral("rounded")) {
        p.drawRoundedRect(r, r.width() * 0.22, r.height() * 0.22);
    } else if (shape == QStringLiteral("square")) {
        p.drawRoundedRect(r, r.width() * 0.06, r.height() * 0.06);
    } else if (shape == QStringLiteral("teardrop")) {
        QPainterPath path;
        const qreal rad = r.width() * 0.5;
        const qreal br = r.width() * 0.12;
        path.moveTo(r.left() + rad, r.top());
        path.arcTo(QRectF(r.right() - 2 * rad, r.top(), 2 * rad, 2 * rad), 90, -90);
        path.lineTo(r.right(), r.bottom() - br);
        path.quadTo(r.right(), r.bottom(), r.right() - br, r.bottom());
        path.lineTo(r.left() + rad, r.bottom());
        path.arcTo(QRectF(r.left(), r.bottom() - 2 * rad, 2 * rad, 2 * rad), 270, -90);
        path.arcTo(QRectF(r.left(), r.top(), 2 * rad, 2 * rad), 180, -90);
        path.closeSubpath();
        p.drawPath(path);
    } else {
        p.drawRect(r);
    }
    return mask;
}

QImage MeFishApps::applyMask(const QImage &src, const QImage &mask) const {
    const int sz = mask.width();
    QImage out(sz, sz, QImage::Format_ARGB32_Premultiplied);
    out.fill(Qt::transparent);
    QPainter p(&out);
    p.setRenderHint(QPainter::Antialiasing, true);
    p.setRenderHint(QPainter::SmoothPixmapTransform, true);
    p.drawImage(0, 0, mask);
    p.setCompositionMode(QPainter::CompositionMode_SourceIn);
    p.drawImage(QRect(0, 0, sz, sz), src);
    return out;
}

QImage MeFishApps::fillToSquare(const QImage &src, int size) const {
    QImage scaled = src.scaled(size, size, Qt::KeepAspectRatio, Qt::SmoothTransformation)
                       .convertToFormat(QImage::Format_ARGB32_Premultiplied);
    // Check if the icon already fills its corners (opaque square / Sailfish full tile)
    const int m = qMax(1, scaled.width() / 10);
    auto alphaAt = [&](int x, int y) {
        if (x < 0 || y < 0 || x >= scaled.width() || y >= scaled.height()) return 0;
        return qAlpha(scaled.pixel(x, y));
    };
    bool fullBleed = (scaled.width() == scaled.height()) &&
                     alphaAt(m, m) > 200 && alphaAt(scaled.width() - 1 - m, m) > 200 &&
                     alphaAt(m, scaled.height() - 1 - m) > 200 &&
                     alphaAt(scaled.width() - 1 - m, scaled.height() - 1 - m) > 200;
    if (fullBleed) return scaled;

    // Otherwise sample dominant color or wrap on a crisp light-slate tile (just like N9 / AmiiGo)
    QImage out(size, size, QImage::Format_ARGB32_Premultiplied);
    // Check if the Sailfish icon already has a rich circular/squircle body filling >65% of the center
    int opaqueCount = 0;
    const int step = qMax(1, size / 16);
    int total = 0;
    for (int y = 0; y < scaled.height(); y += step) {
        for (int x = 0; x < scaled.width(); x += step) {
            ++total;
            if (qAlpha(scaled.pixel(x, y)) > 160) ++opaqueCount;
        }
    }
    if (total > 0 && (double)opaqueCount / total > 0.58) {
        // Fill background with average edge/body color so squircle corners have no dead gaps
        QColor avg = computeAverageColor(scaled);
        out.fill(avg.darker(115));
        QPainter p(&out);
        p.setRenderHint(QPainter::SmoothPixmapTransform, true);
        // Scale up slightly to bleed into the N9 78x78 squircle
        const int bleed = qRound(size * 1.06);
        const int off = (size - bleed) / 2;
        p.drawImage(QRect(off, off, bleed, bleed), scaled);
        return out;
    }

    out.fill(QColor(242, 244, 247));
    QPainter p(&out);
    p.setRenderHint(QPainter::SmoothPixmapTransform, true);
    const int inner = qRound(size * 0.72);
    const int ox = (size - inner) / 2;
    const int oy = (size - inner) / 2;
    p.drawImage(QRect(ox, oy, inner, inner), scaled);
    return out;
}

QColor MeFishApps::computeAverageColor(const QImage &img) const {
    if (img.isNull()) return QColor(48, 56, 68);
    QImage s = img.scaled(8, 8, Qt::IgnoreAspectRatio, Qt::SmoothTransformation).convertToFormat(QImage::Format_ARGB32);
    qint64 r = 0, g = 0, b = 0, n = 0;
    for (int y = 0; y < 8; ++y) {
        for (int x = 0; x < 8; ++x) {
            QRgb px = s.pixel(x, y);
            if (qAlpha(px) < 128) continue;
            r += qRed(px); g += qGreen(px); b += qBlue(px); ++n;
        }
    }
    if (n == 0) return QColor(48, 56, 68);
    return QColor(int(r / n), int(g / n), int(b / n));
}

QImage MeFishApps::renderIcon(const QString &key, const QString &styleOverride, const QString &shapeOverride, int sizePx) const {
    const int sz = qBound(48, sizePx > 0 ? sizePx : 192, 256);
    const QString style = styleOverride.isEmpty() ? m_config->iconStyle() : styleOverride;
    const QString shape = shapeOverride.isEmpty() ? m_config->iconShape() : shapeOverride;
    const bool useN9 = (style == QStringLiteral("n9"));

    QImage result;
    if (m_installed.contains(key)) {
        const MeFishAppEntry e = m_installed.value(key);
        if (e.isSearch) {
            QImage art(m_config->assetsDir() + QStringLiteral("/art/n9_app_search.png"));
            art = art.scaled(sz, sz, Qt::KeepAspectRatio, Qt::SmoothTransformation);
            result = (shape == QStringLiteral("n9") || shape == QStringLiteral("original"))
                         ? art : applyMask(art, shapeMask(shape, sz));
        } else if (useN9 && !e.role.isEmpty()) {
            const QString artName = n9ArtForRole(e.role);
            QImage art(m_config->assetsDir() + QStringLiteral("/art/") + artName);
            if (!art.isNull()) {
                art = art.scaled(sz, sz, Qt::KeepAspectRatio, Qt::SmoothTransformation);
                result = (shape == QStringLiteral("n9") || shape == QStringLiteral("original"))
                             ? art : applyMask(art, shapeMask(shape, sz));
            }
        }
        if (result.isNull()) {
            const QString iconPath = resolveDesktopIconPath(e.iconName);
            QImage raw;
            if (!iconPath.isEmpty()) {
                QImageReader reader(iconPath);
                if (iconPath.endsWith(QStringLiteral(".svg"), Qt::CaseInsensitive)) {
                    reader.setScaledSize(QSize(sz, sz));
                }
                raw = reader.read();
            }
            if (raw.isNull()) {
                raw = QImage(m_config->assetsDir() + QStringLiteral("/art/n9_app_default_application.png"));
            }
            if (shape == QStringLiteral("original")) {
                result = raw.scaled(sz, sz, Qt::KeepAspectRatio, Qt::SmoothTransformation);
            } else {
                result = applyMask(fillToSquare(raw, sz), shapeMask(shape, sz));
            }
        }
        if (!result.isNull()) {
            m_tintCache.insert(key, computeAverageColor(result));
        }
    }
    if (result.isNull()) {
        QImage fallback(m_config->assetsDir() + QStringLiteral("/art/n9_app_default_application.png"));
        result = fallback.scaled(sz, sz, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }
    return result;
}

static QImage loadStatusAsset3x(const QString &assetsDir, const QString &stem) {
    const QString svgPath = assetsDir + QStringLiteral("/svg/") + stem + QStringLiteral(".svg");
    if (QFileInfo::exists(svgPath)) {
        QImageReader reader(svgPath);
        QSize defSz = reader.size();
        if (defSz.width() <= 0 || defSz.height() <= 0) defSz = QSize(24, 24);
        // Rasterize status SVGs at crisp 4x (or native >=64px) so high-DPI status bars have razor-sharp 1px edges
        const int scale = (defSz.height() < 48) ? 4 : (defSz.height() < 96 ? 2 : 1);
        reader.setScaledSize(defSz * scale);
        QImage svgImg = reader.read();
        if (!svgImg.isNull()) return svgImg.convertToFormat(QImage::Format_ARGB32);
    }
    QImage pngImg(assetsDir + QStringLiteral("/art/") + stem + QStringLiteral(".png"));
    return pngImg.isNull() ? pngImg : pngImg.convertToFormat(QImage::Format_ARGB32);
}

QImage MeFishApps::renderStatusCropped(const QString &artName, int fromX1x) const {
    QString stem = artName;
    if (stem.endsWith(QStringLiteral(".png"), Qt::CaseInsensitive) ||
        stem.endsWith(QStringLiteral(".svg"), Qt::CaseInsensitive)) {
        stem.chop(4);
    }
    QImage b = loadStatusAsset3x(m_config->assetsDir(), stem);
    if (b.isNull()) return b;
    // Scale fromX1x proportionally to actual rasterized height (1x N9 status icon height is 16px, 3x is 48px, 4x is 64px)
    const double scaleK = qMax(1.0, b.height() / 16.0);
    const int fromX = qBound(0, qRound(fromX1x * scaleK), b.width() - 1);
    int l = b.width(), t = b.height(), r = -1, btm = -1;
    // For battery / network consistency, use full battery8 or network5 bounds when requested via prefix
    QImage ref = b;
    if (stem.startsWith(QStringLiteral("n9_status_battery"))) {
        QImage ref8 = loadStatusAsset3x(m_config->assetsDir(), QStringLiteral("n9_status_battery8"));
        if (!ref8.isNull() && ref8.size() == b.size()) ref = ref8;
    } else if (stem.startsWith(QStringLiteral("n9_status_network"))) {
        QImage ref5 = loadStatusAsset3x(m_config->assetsDir(), QStringLiteral("n9_status_network5"));
        if (!ref5.isNull() && ref5.size() == b.size()) ref = ref5;
    }
    for (int y = 0; y < ref.height(); ++y) {
        for (int x = fromX; x < ref.width(); ++x) {
            if (qAlpha(ref.pixel(x, y)) > 40) {
                if (x < l) l = x;
                if (x > r) r = x;
                if (y < t) t = y;
                if (y > btm) btm = y;
            }
        }
    }
    if (r < l || btm < t) return b;
    return b.copy(QRect(l, t, r - l + 1, btm - t + 1));
}

MeFishIconProvider::MeFishIconProvider(MeFishApps *apps)
    : QQuickImageProvider(QQuickImageProvider::Image), m_apps(apps) {}

QImage MeFishIconProvider::requestImage(const QString &id, QSize *size, const QSize &requestedSize) {
    // Format 1: "status/<artName>/<fromX1x>" -> ink-cropped N9 status icon
    if (id.startsWith(QStringLiteral("status/"))) {
        const QStringList parts = id.split(QLatin1Char('/'));
        const QString artName = parts.value(1);
        const int fromX = parts.value(2).toInt();
        QImage img = m_apps->renderStatusCropped(artName, fromX);
        if (size) *size = img.size();
        return img;
    }
    // Format 2: "<rev>/<style>/<shape>/<percentEncodedKey>"
    const QStringList parts = id.split(QLatin1Char('/'));
    QString style, shape, key;
    if (parts.size() >= 4) {
        style = parts[1];
        shape = parts[2];
        key = QUrl::fromPercentEncoding(parts.mid(3).join(QLatin1Char('/')).toLatin1());
    } else {
        key = QUrl::fromPercentEncoding(id.toLatin1());
    }
    const int req = requestedSize.width() > 0 ? qMax(requestedSize.width(), requestedSize.height()) : 192;
    QImage img = m_apps->renderIcon(key, style, shape, req);
    if (size) *size = img.size();
    return img;
}
