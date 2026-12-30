#include "mefish_config.h"

#include <QByteArray>
#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QJsonDocument>
#include <QLocale>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QUrl>
#include <cmath>

static MeFishConfig *g_configInstance = nullptr;

MeFishConfig *MeFishConfig::instance() {
    if (!g_configInstance) {
        g_configInstance = new MeFishConfig();
    }
    return g_configInstance;
}

MeFishConfig::MeFishConfig(QObject *parent) : QObject(parent) {
    if (!g_configInstance) g_configInstance = this;

    // Resolve assets directory (installed RPM path first, then dev/local fallback).
    const QStringList candidates = {
        QStringLiteral("/usr/share/harbour-mefish/assets"),
        QDir::homePath() + QStringLiteral("/.local/share/harbour-mefish/assets"),
        QDir::currentPath() + QStringLiteral("/assets")
    };
    for (const QString &c : candidates) {
        if (QDir(c + QStringLiteral("/art")).exists()) {
            m_assetsDir = c;
            break;
        }
    }
    if (m_assetsDir.isEmpty()) {
        m_assetsDir = QStringLiteral("/usr/share/harbour-mefish/assets");
    }

    QDir().mkpath(configDir());
    QDir().mkpath(cacheDir());
    detectDisplayCutout();
    load();

    m_reloadDebounce.setSingleShot(true);
    m_reloadDebounce.setInterval(120);
    connect(&m_reloadDebounce, &QTimer::timeout, this, [this]() {
        if (!m_saving) {
            load();
            emit changed();
            emit iconsChanged();
            emit languageChanged();
            emit weatherChanged();
            emit wallpaperChanged();
            emit demoModeChanged();
        }
        refreshWatcher();
    });
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this]() {
        if (!m_saving) m_reloadDebounce.start();
    });
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this]() {
        if (!m_saving) m_reloadDebounce.start();
    });
    refreshWatcher();
}

QString MeFishConfig::configDir() const {
    return QDir::homePath() + QStringLiteral("/.config/mefish");
}

QString MeFishConfig::cacheDir() const {
    return QDir::homePath() + QStringLiteral("/.cache/mefish");
}

QString MeFishConfig::settingsFile() const {
    return configDir() + QStringLiteral("/settings.json");
}

QString MeFishConfig::assetsDir() const {
    return m_assetsDir;
}

QString MeFishConfig::wallpaperPath() const {
    QString p = configDir() + QStringLiteral("/wallpaper.jpg");
    return QFileInfo::exists(p) ? p : QString();
}

bool MeFishConfig::hasWallpaper() const {
    return QFileInfo::exists(configDir() + QStringLiteral("/wallpaper.jpg"));
}

void MeFishConfig::refreshWatcher() {
    if (!m_watcher.directories().contains(configDir())) {
        m_watcher.addPath(configDir());
    }
    if (QFileInfo::exists(settingsFile()) && !m_watcher.files().contains(settingsFile())) {
        m_watcher.addPath(settingsFile());
    }
}

void MeFishConfig::detectDisplayCutout() {
    auto parseMetricsText = [this](const QString &text) {
        // Parse all cutouts = [[x, y, w, h], ...] tuples; merge any top-area cutouts (y < 220).
        QRegularExpression cutLineRe(QStringLiteral("cutouts\\s*=\\s*\\[([^\\n\\r]+)\\]"));
        QRegularExpression tuple4Re(QStringLiteral("\\[\\s*(-?\\d+)\\s*,\\s*(-?\\d+)\\s*,\\s*(\\d+)\\s*,\\s*(\\d+)\\s*\\]"));
        auto cutLineIt = cutLineRe.globalMatch(text);
        while (cutLineIt.hasNext()) {
            const QString body = cutLineIt.next().captured(1);
            QRect merged;
            auto tIt = tuple4Re.globalMatch(body);
            while (tIt.hasNext()) {
                const auto m = tIt.next();
                const int cx = m.captured(1).toInt();
                const int cy = std::max(0, m.captured(2).toInt());
                const int cw = m.captured(3).toInt();
                const int ch = m.captured(4).toInt();
                if (cw > 0 && ch > 0 && cy < 220) {
                    const QRect r(cx, cy, cw, ch);
                    merged = merged.isNull() ? r : merged.united(r);
                }
            }
            if (!merged.isNull()) {
                m_cutout = merged;
            }
        }

        // Parse rounded_corners = [[cx, cy, radius], ...] (topLeft, topRight, bottomLeft, bottomRight).
        QRegularExpression corLineRe(QStringLiteral("rounded_corners\\s*=\\s*\\[([^\\n\\r]+)\\]"));
        QRegularExpression tuple3Re(QStringLiteral("\\[\\s*(-?\\d+)\\s*,\\s*(-?\\d+)\\s*,\\s*(\\d+)\\s*\\]"));
        auto corLineIt = corLineRe.globalMatch(text);
        while (corLineIt.hasNext()) {
            const QString body = corLineIt.next().captured(1);
            int idx = 0;
            int topR = 0;
            int botR = 0;
            auto tIt = tuple3Re.globalMatch(body);
            while (tIt.hasNext()) {
                const int r = tIt.next().captured(3).toInt();
                if (idx < 2) topR = std::max(topR, r);
                else botR = std::max(botR, r);
                ++idx;
            }
            if (topR > 0 || botR > 0) {
                m_cornerRadius = topR > 0 ? topR : botR;
                m_bottomCornerRadius = botR > 0 ? botR : topR;
            }
        }
    };

    // 1. Scan /etc/dconf/db/vendor.d recursively
    QDir vd(QStringLiteral("/etc/dconf/db/vendor.d"));
    if (vd.exists()) {
        QDirIterator it(vd.absolutePath(), QDir::Files, QDirIterator::Subdirectories);
        while (it.hasNext()) {
            QFile f(it.next());
            if (f.open(QIODevice::ReadOnly | QIODevice::Text)) {
                parseMetricsText(QString::fromUtf8(f.readAll()));
            }
        }
    }

    // 2. Also query live dconf /desktop/sailfish/silica/ so user/runtime overrides always take precedence
    QProcess p;
    p.start(QStringLiteral("dconf"), {QStringLiteral("dump"), QStringLiteral("/desktop/sailfish/silica/")});
    if (p.waitForFinished(400) && p.exitCode() == 0) {
        const QString dconfOut = QString::fromUtf8(p.readAllStandardOutput());
        if (!dconfOut.isEmpty()) {
            parseMetricsText(dconfOut);
        }
    }
}

void MeFishConfig::syncSystemDisplayMetrics(int cutX, int cutY, int cutW, int cutH, int topCornerR, int bottomCornerR) {
    const QRect nextCut = (cutW > 0 && cutH > 0) ? QRect(cutX, std::max(0, cutY), cutW, cutH) : QRect();
    const int nextTopR = std::max(0, topCornerR);
    const int nextBotR = std::max(0, bottomCornerR > 0 ? bottomCornerR : topCornerR);
    if (nextCut == m_cutout && nextTopR == m_cornerRadius && nextBotR == m_bottomCornerRadius) {
        return;
    }
    m_cutout = nextCut;
    m_cornerRadius = nextTopR;
    m_bottomCornerRadius = nextBotR;
    emit displayMetricsChanged();
}

void MeFishConfig::load() {
    QFile f(settingsFile());
    if (f.open(QIODevice::ReadOnly)) {
        QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
        if (doc.isObject()) {
            QJsonObject o = doc.object();
            auto dbl = [&](const char *k, double def, double lo, double hi) {
                double v = o.value(QLatin1String(k)).toDouble(def);
                return qBound(lo, v, hi);
            };
            m_appsScale = dbl("appsScale", 1.0, 0.8, 1.3);
            m_todayScale = dbl("todayScale", 1.0, 0.8, 1.3);
            m_statusBarScale = dbl("statusBarScale", 1.0, 0.7, 1.6);
            m_switcherScale = dbl("switcherScale", 1.0, 0.8, 1.3);
            m_textScale = dbl("textScale", 1.0, 0.7, 1.3);
            m_iconScale = dbl("iconScale", 1.0, 0.7, 1.3);

            m_iconStyle = o.value(QStringLiteral("iconStyle")).toString(QStringLiteral("n9"));
            m_iconShape = o.value(QStringLiteral("iconShape")).toString(QStringLiteral("n9"));
            m_badges = o.value(QStringLiteral("badges")).toString(QStringLiteral("count"));

            m_showOperator = o.value(QStringLiteral("showOperator")).toBool(true);
            m_systemStatusBar = o.value(QStringLiteral("systemStatusBar")).toBool(false);
            m_showScrollbars = o.value(QStringLiteral("showScrollbars")).toBool(true);
            m_pullDown = o.value(QStringLiteral("pullDown")).toString(QStringLiteral("search"));
            m_doubleTapSleep = o.value(QStringLiteral("doubleTapSleep")).toBool(false);
            m_haptics = o.value(QStringLiteral("haptics")).toBool(true);
            m_language = o.value(QStringLiteral("language")).toString(QStringLiteral("auto"));

            m_switcherLargeMax = qBound(4, o.value(QStringLiteral("switcherLargeMax")).toInt(10), 12);
            m_livePreviews = o.value(QStringLiteral("livePreviews")).toBool(true);
            m_overviewMode = o.value(QStringLiteral("overviewMode")).toString(QStringLiteral("auto"));
            m_overviewHeaders = o.value(QStringLiteral("overviewHeaders")).toBool(false);
            m_overviewCoverActions = o.value(QStringLiteral("overviewCoverActions")).toBool(true);

            m_weatherMode = o.value(QStringLiteral("weatherMode")).toString(QStringLiteral("off"));
            m_weatherCity = o.value(QStringLiteral("weatherCity")).toString();
            m_weatherLat = o.value(QStringLiteral("weatherLat")).toDouble(0.0);
            m_weatherLon = o.value(QStringLiteral("weatherLon")).toDouble(0.0);
            m_weatherFahrenheit = o.value(QStringLiteral("weatherFahrenheit")).toBool(false);

            m_wallpaperDim = dbl("wallpaperDim", 0.4, 0.0, 0.9);
            m_wallpaperBlur = dbl("wallpaperBlur", 0.6, 0.0, 1.0);
            m_wallpaperParallax = o.value(QStringLiteral("wallpaperParallax")).toBool(true);
            m_wallpaperTopShade = o.value(QStringLiteral("wallpaperTopShade")).toBool(true);
            m_wallpaperNowPlaying = o.value(QStringLiteral("wallpaperNowPlaying")).toBool(false);

            m_showOngoing = o.value(QStringLiteral("showOngoing")).toBool(true);
            m_tourDone = o.value(QStringLiteral("tourDone")).toBool(false);
            m_demoMode = o.value(QStringLiteral("demoMode")).toBool(false);
        }
    }
    QFileInfo wi(configDir() + QStringLiteral("/wallpaper.jpg"));
    m_wallpaperStamp = wi.exists() ? wi.lastModified().toMSecsSinceEpoch() : 0;
}

void MeFishConfig::save() {
    m_saving = true;
    QJsonObject o;
    o.insert(QStringLiteral("appsScale"), m_appsScale);
    o.insert(QStringLiteral("todayScale"), m_todayScale);
    o.insert(QStringLiteral("statusBarScale"), m_statusBarScale);
    o.insert(QStringLiteral("switcherScale"), m_switcherScale);
    o.insert(QStringLiteral("textScale"), m_textScale);
    o.insert(QStringLiteral("iconScale"), m_iconScale);

    o.insert(QStringLiteral("iconStyle"), m_iconStyle);
    o.insert(QStringLiteral("iconShape"), m_iconShape);
    o.insert(QStringLiteral("badges"), m_badges);

    o.insert(QStringLiteral("showOperator"), m_showOperator);
    o.insert(QStringLiteral("systemStatusBar"), m_systemStatusBar);
    o.insert(QStringLiteral("showScrollbars"), m_showScrollbars);
    o.insert(QStringLiteral("pullDown"), m_pullDown);
    o.insert(QStringLiteral("doubleTapSleep"), m_doubleTapSleep);
    o.insert(QStringLiteral("haptics"), m_haptics);
    o.insert(QStringLiteral("language"), m_language);

    o.insert(QStringLiteral("switcherLargeMax"), m_switcherLargeMax);
    o.insert(QStringLiteral("livePreviews"), m_livePreviews);
    o.insert(QStringLiteral("overviewMode"), m_overviewMode);
    o.insert(QStringLiteral("overviewHeaders"), m_overviewHeaders);
    o.insert(QStringLiteral("overviewCoverActions"), m_overviewCoverActions);

    o.insert(QStringLiteral("weatherMode"), m_weatherMode);
    o.insert(QStringLiteral("weatherCity"), m_weatherCity);
    o.insert(QStringLiteral("weatherLat"), m_weatherLat);
    o.insert(QStringLiteral("weatherLon"), m_weatherLon);
    o.insert(QStringLiteral("weatherFahrenheit"), m_weatherFahrenheit);

    o.insert(QStringLiteral("wallpaperDim"), m_wallpaperDim);
    o.insert(QStringLiteral("wallpaperBlur"), m_wallpaperBlur);
    o.insert(QStringLiteral("wallpaperParallax"), m_wallpaperParallax);
    o.insert(QStringLiteral("wallpaperTopShade"), m_wallpaperTopShade);
    o.insert(QStringLiteral("wallpaperNowPlaying"), m_wallpaperNowPlaying);

    o.insert(QStringLiteral("showOngoing"), m_showOngoing);
    o.insert(QStringLiteral("tourDone"), m_tourDone);
    o.insert(QStringLiteral("demoMode"), m_demoMode);

    const QString tmp = settingsFile() + QStringLiteral(".tmp");
    QFile f(tmp);
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.write(QJsonDocument(o).toJson(QJsonDocument::Indented));
        f.flush();
        f.close();
        QFile::remove(settingsFile());
        QFile::rename(tmp, settingsFile());
    }
    refreshWatcher();
    QTimer::singleShot(150, this, [this]() { m_saving = false; });
}

#define SET_DBL(member, lo, hi, sig) do { \
    double nv = qBound(lo, v, hi); \
    if (std::fabs(member - nv) < 1e-4) return; \
    member = nv; save(); emit sig(); \
} while (0)

#define SET_VAL(member, sig) do { \
    if (member == v) return; \
    member = v; save(); emit sig(); \
} while (0)

void MeFishConfig::setAppsScale(double v) { SET_DBL(m_appsScale, 0.8, 1.3, changed); }
void MeFishConfig::setTodayScale(double v) { SET_DBL(m_todayScale, 0.8, 1.3, changed); }
void MeFishConfig::setStatusBarScale(double v) { SET_DBL(m_statusBarScale, 0.7, 1.6, changed); }
void MeFishConfig::setSwitcherScale(double v) { SET_DBL(m_switcherScale, 0.8, 1.3, changed); }
void MeFishConfig::setTextScale(double v) { SET_DBL(m_textScale, 0.7, 1.3, changed); }
void MeFishConfig::setIconScale(double v) { SET_DBL(m_iconScale, 0.7, 1.3, changed); }

void MeFishConfig::setIconStyle(const QString &v) {
    if (m_iconStyle == v) return;
    m_iconStyle = v;
    ++m_iconRevision;
    save();
    emit iconsChanged();
}

void MeFishConfig::setIconShape(const QString &v) {
    if (m_iconShape == v) return;
    m_iconShape = v;
    ++m_iconRevision;
    save();
    emit iconsChanged();
}

void MeFishConfig::setBadges(const QString &v) { SET_VAL(m_badges, changed); }
void MeFishConfig::setShowOperator(bool v) { SET_VAL(m_showOperator, changed); }
void MeFishConfig::setSystemStatusBar(bool v) { SET_VAL(m_systemStatusBar, changed); }
void MeFishConfig::setShowScrollbars(bool v) { SET_VAL(m_showScrollbars, changed); }
void MeFishConfig::setPullDown(const QString &v) { SET_VAL(m_pullDown, changed); }
void MeFishConfig::setDoubleTapSleep(bool v) { SET_VAL(m_doubleTapSleep, changed); }
void MeFishConfig::setHaptics(bool v) { SET_VAL(m_haptics, changed); }
void MeFishConfig::setLanguage(const QString &v) {
    if (m_language == v) return;
    m_language = v;
    save();
    emit languageChanged();
    emit iconsChanged();
}
bool MeFishConfig::isZh() const {
    if (m_language == QStringLiteral("zh")) return true;
    if (m_language == QStringLiteral("en")) return false;
    return QLocale::system().name().toLower().startsWith(QStringLiteral("zh"));
}
void MeFishConfig::setSwitcherLargeMax(int v) {
    int nv = qBound(4, v, 12);
    if (m_switcherLargeMax == nv) return;
    m_switcherLargeMax = nv;
    save();
    emit changed();
}
void MeFishConfig::setLivePreviews(bool v) { SET_VAL(m_livePreviews, changed); }
void MeFishConfig::setOverviewMode(const QString &v) { SET_VAL(m_overviewMode, changed); }
void MeFishConfig::setOverviewHeaders(bool v) { SET_VAL(m_overviewHeaders, changed); }
void MeFishConfig::setOverviewCoverActions(bool v) { SET_VAL(m_overviewCoverActions, changed); }

void MeFishConfig::setWeatherMode(const QString &v) { SET_VAL(m_weatherMode, weatherChanged); }
void MeFishConfig::setWeatherCity(const QString &v) { SET_VAL(m_weatherCity, weatherChanged); }
void MeFishConfig::setWeatherLat(double v) { SET_DBL(m_weatherLat, -90.0, 90.0, weatherChanged); }
void MeFishConfig::setWeatherLon(double v) { SET_DBL(m_weatherLon, -180.0, 180.0, weatherChanged); }
void MeFishConfig::setWeatherFahrenheit(bool v) { SET_VAL(m_weatherFahrenheit, weatherChanged); }

void MeFishConfig::setWallpaperDim(double v) { SET_DBL(m_wallpaperDim, 0.0, 0.9, wallpaperChanged); }
void MeFishConfig::setWallpaperBlur(double v) { SET_DBL(m_wallpaperBlur, 0.0, 1.0, wallpaperChanged); }
void MeFishConfig::setWallpaperParallax(bool v) { SET_VAL(m_wallpaperParallax, wallpaperChanged); }
void MeFishConfig::setWallpaperTopShade(bool v) { SET_VAL(m_wallpaperTopShade, wallpaperChanged); }
void MeFishConfig::setWallpaperNowPlaying(bool v) { SET_VAL(m_wallpaperNowPlaying, wallpaperChanged); }

void MeFishConfig::setShowOngoing(bool v) { SET_VAL(m_showOngoing, changed); }
void MeFishConfig::setTourDone(bool v) { SET_VAL(m_tourDone, changed); }
void MeFishConfig::setDemoMode(bool v) { SET_VAL(m_demoMode, demoModeChanged); }

bool MeFishConfig::setWallpaperFromFile(const QString &path) {
    QString local = path;
    if (local.startsWith(QStringLiteral("file://"))) {
        local = QUrl(local).toLocalFile();
    }
    QImage img(local);
    if (img.isNull()) return false;
    // Scale down huge photos to max 2400px on long edge so GPU blur stays silky at 120Hz.
    const int maxDim = 2400;
    if (img.width() > maxDim || img.height() > maxDim) {
        img = img.scaled(maxDim, maxDim, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }
    const QString dst = configDir() + QStringLiteral("/wallpaper.jpg");
    const QString tmp = configDir() + QStringLiteral("/wallpaper.tmp.jpg");
    if (!img.save(tmp, "JPEG", 92)) {
        QFile::remove(tmp);
        return false;
    }
    QFile::remove(dst);
    if (!QFile::rename(tmp, dst)) {
        QFile::remove(tmp);
        return false;
    }
    m_wallpaperStamp = QDateTime::currentMSecsSinceEpoch();
    emit wallpaperChanged();
    return true;
}

void MeFishConfig::removeWallpaper() {
    QFile::remove(configDir() + QStringLiteral("/wallpaper.jpg"));
    m_wallpaperStamp = 0;
    emit wallpaperChanged();
}

QVariantList MeFishConfig::listGalleryImages() const {
    QVariantList out;
    const QStringList dirs = {
        QDir::homePath() + QStringLiteral("/Pictures"),
        QDir::homePath() + QStringLiteral("/Downloads"),
        QStringLiteral("/usr/share/ambience")
    };
    const QStringList filters = {
        QStringLiteral("*.jpg"), QStringLiteral("*.jpeg"),
        QStringLiteral("*.png"), QStringLiteral("*.webp")
    };
    struct ImgInfo { QString path; QString name; qint64 mtime; };
    QList<ImgInfo> found;
    for (const QString &d : dirs) {
        if (!QDir(d).exists()) continue;
        QDirIterator it(d, filters, QDir::Files, QDirIterator::Subdirectories);
        while (it.hasNext() && found.size() < 120) {
            QFileInfo fi(it.next());
            if (fi.size() < 4096) continue;
            if (fi.fileName().startsWith(QStringLiteral("sd_qa_"))) continue;
            found.append({fi.absoluteFilePath(), fi.fileName(), fi.lastModified().toMSecsSinceEpoch()});
        }
    }
    std::sort(found.begin(), found.end(), [](const ImgInfo &a, const ImgInfo &b) {
        return a.mtime > b.mtime;
    });
    for (const auto &img : found) {
        QVariantMap m;
        m.insert(QStringLiteral("path"), img.path);
        m.insert(QStringLiteral("url"), QUrl::fromLocalFile(img.path).toString());
        m.insert(QStringLiteral("name"), img.name);
        out.append(m);
    }
    return out;
}

QString MeFishConfig::createBackup() const {
    QString dir = QDir::homePath() + QStringLiteral("/Documents/MeFish");
    QDir().mkpath(dir);
    QString name = QStringLiteral("Harmattan-Home-backup-%1.json")
                       .arg(QDateTime::currentDateTime().toString(QStringLiteral("yyyy-MM-dd-HHmmss")));
    QString outPath = dir + QLatin1Char('/') + name;

    QJsonObject root;
    root.insert(QStringLiteral("format"), QStringLiteral("mefish-harmattan-backup"));
    root.insert(QStringLiteral("version"), 1);
    root.insert(QStringLiteral("app"), version());
    root.insert(QStringLiteral("saved"), QDateTime::currentMSecsSinceEpoch());

    auto readJson = [](const QString &p) -> QJsonObject {
        QFile f(p);
        if (!f.open(QIODevice::ReadOnly)) return QJsonObject();
        return QJsonDocument::fromJson(f.readAll()).object();
    };
    root.insert(QStringLiteral("settings"), readJson(settingsFile()));
    root.insert(QStringLiteral("layout"), readJson(configDir() + QStringLiteral("/layout.json")));
    root.insert(QStringLiteral("feeds"), readJson(configDir() + QStringLiteral("/feeds.json")));

    QFile wf(configDir() + QStringLiteral("/wallpaper.jpg"));
    if (wf.open(QIODevice::ReadOnly)) {
        root.insert(QStringLiteral("wallpaper"), QString::fromLatin1(wf.readAll().toBase64()));
    }

    QFile out(outPath);
    if (!out.open(QIODevice::WriteOnly | QIODevice::Truncate)) return QString();
    out.write(QJsonDocument(root).toJson(QJsonDocument::Compact));
    return outPath;
}

QVariantList MeFishConfig::listBackups() const {
    QVariantList out;
    const QStringList dirs = {
        QDir::homePath() + QStringLiteral("/Documents/MeFish"),
        QDir::homePath() + QStringLiteral("/Downloads")
    };
    for (const QString &d : dirs) {
        QDir dir(d);
        if (!dir.exists()) continue;
        const QFileInfoList files = dir.entryInfoList(
            {QStringLiteral("*backup*.json"), QStringLiteral("*mefish*.json")},
            QDir::Files, QDir::Time);
        for (const QFileInfo &fi : files) {
            QVariantMap m;
            m.insert(QStringLiteral("path"), fi.absoluteFilePath());
            m.insert(QStringLiteral("name"), fi.fileName());
            m.insert(QStringLiteral("date"), fi.lastModified().toString(QStringLiteral("yyyy-MM-dd HH:mm")));
            out.append(m);
        }
    }
    return out;
}

bool MeFishConfig::restoreBackup(const QString &path) {
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) return false;
    QJsonObject root = QJsonDocument::fromJson(f.readAll()).object();
    if (root.value(QStringLiteral("format")).toString() != QStringLiteral("mefish-harmattan-backup")) {
        return false;
    }
    auto writeJson = [](const QString &p, const QJsonObject &obj) {
        if (obj.isEmpty()) return;
        QFile out(p);
        if (out.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            out.write(QJsonDocument(obj).toJson(QJsonDocument::Indented));
        }
    };
    m_saving = true;
    writeJson(settingsFile(), root.value(QStringLiteral("settings")).toObject());
    writeJson(configDir() + QStringLiteral("/layout.json"), root.value(QStringLiteral("layout")).toObject());
    writeJson(configDir() + QStringLiteral("/feeds.json"), root.value(QStringLiteral("feeds")).toObject());

    QString wallB64 = root.value(QStringLiteral("wallpaper")).toString();
    QString dst = configDir() + QStringLiteral("/wallpaper.jpg");
    if (wallB64.isEmpty()) {
        QFile::remove(dst);
    } else {
        QFile wf(dst);
        if (wf.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            wf.write(QByteArray::fromBase64(wallB64.toLatin1()));
        }
    }
    load();
    m_saving = false;
    ++m_iconRevision;
    emit changed();
    emit iconsChanged();
    emit weatherChanged();
    emit wallpaperChanged();
    emit demoModeChanged();
    emit restored();
    return true;
}

QString MeFishConfig::readChangelog() const {
    QStringList paths = {
        m_assetsDir + QStringLiteral("/UPSTREAM_CHANGELOG.md"),
        m_assetsDir + QStringLiteral("/CHANGELOG.md")
    };
    for (const QString &p : paths) {
        QFile f(p);
        if (f.open(QIODevice::ReadOnly | QIODevice::Text)) {
            return QString::fromUtf8(f.readAll());
        }
    }
    return QStringLiteral("## 1.0.0\n- Initial Sailfish OS port of Project-AmiiGo (Harmattan Home).\n");
}

QString MeFishConfig::artUrl(const QString &name) const {
    QString stem = name;
    if (stem.endsWith(QStringLiteral(".png"), Qt::CaseInsensitive) ||
        stem.endsWith(QStringLiteral(".svg"), Qt::CaseInsensitive)) {
        stem.chop(4);
    }
    const QString svgPath = m_assetsDir + QStringLiteral("/svg/") + stem + QStringLiteral(".svg");
    if (QFileInfo::exists(svgPath)) {
        return QUrl::fromLocalFile(svgPath).toString();
    }
    return QUrl::fromLocalFile(m_assetsDir + QStringLiteral("/art/") + stem + QStringLiteral(".png")).toString();
}

QString MeFishConfig::fontUrl(const QString &name) const {
    QString fn = name.endsWith(QStringLiteral(".ttf")) ? name : (name + QStringLiteral(".ttf"));
    return QUrl::fromLocalFile(m_assetsDir + QStringLiteral("/fonts/") + fn).toString();
}
