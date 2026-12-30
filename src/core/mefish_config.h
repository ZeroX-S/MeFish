#ifndef MEFISH_CONFIG_H
#define MEFISH_CONFIG_H

#include <QFileSystemWatcher>
#include <QJsonObject>
#include <QObject>
#include <QRect>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>

class MeFishConfig : public QObject {
    Q_OBJECT

    Q_PROPERTY(double appsScale READ appsScale WRITE setAppsScale NOTIFY changed)
    Q_PROPERTY(double todayScale READ todayScale WRITE setTodayScale NOTIFY changed)
    Q_PROPERTY(double statusBarScale READ statusBarScale WRITE setStatusBarScale NOTIFY changed)
    Q_PROPERTY(double switcherScale READ switcherScale WRITE setSwitcherScale NOTIFY changed)
    Q_PROPERTY(double textScale READ textScale WRITE setTextScale NOTIFY changed)
    Q_PROPERTY(double iconScale READ iconScale WRITE setIconScale NOTIFY changed)

    Q_PROPERTY(QString iconStyle READ iconStyle WRITE setIconStyle NOTIFY iconsChanged)
    Q_PROPERTY(QString iconShape READ iconShape WRITE setIconShape NOTIFY iconsChanged)
    Q_PROPERTY(QString badges READ badges WRITE setBadges NOTIFY changed)

    Q_PROPERTY(bool showOperator READ showOperator WRITE setShowOperator NOTIFY changed)
    Q_PROPERTY(bool systemStatusBar READ systemStatusBar WRITE setSystemStatusBar NOTIFY changed)
    Q_PROPERTY(bool showScrollbars READ showScrollbars WRITE setShowScrollbars NOTIFY changed)
    Q_PROPERTY(QString pullDown READ pullDown WRITE setPullDown NOTIFY changed)
    Q_PROPERTY(bool doubleTapSleep READ doubleTapSleep WRITE setDoubleTapSleep NOTIFY changed)
    Q_PROPERTY(bool haptics READ haptics WRITE setHaptics NOTIFY changed)

    Q_PROPERTY(QString language READ language WRITE setLanguage NOTIFY languageChanged)
    Q_PROPERTY(bool isZh READ isZh NOTIFY languageChanged)

    Q_PROPERTY(int switcherLargeMax READ switcherLargeMax WRITE setSwitcherLargeMax NOTIFY changed)
    Q_PROPERTY(bool livePreviews READ livePreviews WRITE setLivePreviews NOTIFY changed)
    Q_PROPERTY(QString overviewMode READ overviewMode WRITE setOverviewMode NOTIFY changed)
    Q_PROPERTY(bool overviewHeaders READ overviewHeaders WRITE setOverviewHeaders NOTIFY changed)
    Q_PROPERTY(bool overviewCoverActions READ overviewCoverActions WRITE setOverviewCoverActions NOTIFY changed)

    Q_PROPERTY(QString weatherMode READ weatherMode WRITE setWeatherMode NOTIFY weatherChanged)
    Q_PROPERTY(QString weatherCity READ weatherCity WRITE setWeatherCity NOTIFY weatherChanged)
    Q_PROPERTY(double weatherLat READ weatherLat WRITE setWeatherLat NOTIFY weatherChanged)
    Q_PROPERTY(double weatherLon READ weatherLon WRITE setWeatherLon NOTIFY weatherChanged)
    Q_PROPERTY(bool weatherFahrenheit READ weatherFahrenheit WRITE setWeatherFahrenheit NOTIFY weatherChanged)

    Q_PROPERTY(QString wallpaperPath READ wallpaperPath NOTIFY wallpaperChanged)
    Q_PROPERTY(qint64 wallpaperStamp READ wallpaperStamp NOTIFY wallpaperChanged)
    Q_PROPERTY(bool hasWallpaper READ hasWallpaper NOTIFY wallpaperChanged)
    Q_PROPERTY(double wallpaperDim READ wallpaperDim WRITE setWallpaperDim NOTIFY wallpaperChanged)
    Q_PROPERTY(double wallpaperBlur READ wallpaperBlur WRITE setWallpaperBlur NOTIFY wallpaperChanged)
    Q_PROPERTY(bool wallpaperParallax READ wallpaperParallax WRITE setWallpaperParallax NOTIFY wallpaperChanged)
    Q_PROPERTY(bool wallpaperTopShade READ wallpaperTopShade WRITE setWallpaperTopShade NOTIFY wallpaperChanged)
    Q_PROPERTY(bool wallpaperNowPlaying READ wallpaperNowPlaying WRITE setWallpaperNowPlaying NOTIFY wallpaperChanged)

    Q_PROPERTY(bool showOngoing READ showOngoing WRITE setShowOngoing NOTIFY changed)
    Q_PROPERTY(bool tourDone READ tourDone WRITE setTourDone NOTIFY changed)
    Q_PROPERTY(bool demoMode READ demoMode WRITE setDemoMode NOTIFY demoModeChanged)

    Q_PROPERTY(int cutoutX READ cutoutX NOTIFY displayMetricsChanged)
    Q_PROPERTY(int cutoutY READ cutoutY NOTIFY displayMetricsChanged)
    Q_PROPERTY(int cutoutW READ cutoutW NOTIFY displayMetricsChanged)
    Q_PROPERTY(int cutoutH READ cutoutH NOTIFY displayMetricsChanged)
    Q_PROPERTY(int cutoutSafeTop READ cutoutSafeTop NOTIFY displayMetricsChanged)
    Q_PROPERTY(int cornerRadius READ cornerRadius NOTIFY displayMetricsChanged)
    Q_PROPERTY(int bottomCornerRadius READ bottomCornerRadius NOTIFY displayMetricsChanged)
    Q_PROPERTY(QString assetsDir READ assetsDir CONSTANT)
    Q_PROPERTY(QString version READ version CONSTANT)
    Q_PROPERTY(int iconRevision READ iconRevision NOTIFY iconsChanged)

public:
    explicit MeFishConfig(QObject *parent = nullptr);
    static MeFishConfig *instance();

    QString configDir() const;
    QString cacheDir() const;
    QString settingsFile() const;
    QString assetsDir() const;
    QString version() const { return QStringLiteral("2.0.0"); }

    double appsScale() const { return m_appsScale; }
    void setAppsScale(double v);
    double todayScale() const { return m_todayScale; }
    void setTodayScale(double v);
    double statusBarScale() const { return m_statusBarScale; }
    void setStatusBarScale(double v);
    double switcherScale() const { return m_switcherScale; }
    void setSwitcherScale(double v);
    double textScale() const { return m_textScale; }
    void setTextScale(double v);
    double iconScale() const { return m_iconScale; }
    void setIconScale(double v);

    QString iconStyle() const { return m_iconStyle; }
    void setIconStyle(const QString &v);
    QString iconShape() const { return m_iconShape; }
    void setIconShape(const QString &v);
    QString badges() const { return m_badges; }
    void setBadges(const QString &v);

    bool showOperator() const { return m_showOperator; }
    void setShowOperator(bool v);
    bool systemStatusBar() const { return m_systemStatusBar; }
    void setSystemStatusBar(bool v);
    bool showScrollbars() const { return m_showScrollbars; }
    void setShowScrollbars(bool v);
    QString pullDown() const { return m_pullDown; }
    void setPullDown(const QString &v);
    bool doubleTapSleep() const { return m_doubleTapSleep; }
    void setDoubleTapSleep(bool v);
    bool haptics() const { return m_haptics; }
    void setHaptics(bool v);

    QString language() const { return m_language; }
    void setLanguage(const QString &v);
    bool isZh() const;

    int switcherLargeMax() const { return m_switcherLargeMax; }
    void setSwitcherLargeMax(int v);
    bool livePreviews() const { return m_livePreviews; }
    void setLivePreviews(bool v);
    QString overviewMode() const { return m_overviewMode; }
    void setOverviewMode(const QString &v);
    bool overviewHeaders() const { return m_overviewHeaders; }
    void setOverviewHeaders(bool v);
    bool overviewCoverActions() const { return m_overviewCoverActions; }
    void setOverviewCoverActions(bool v);

    QString weatherMode() const { return m_weatherMode; }
    void setWeatherMode(const QString &v);
    QString weatherCity() const { return m_weatherCity; }
    void setWeatherCity(const QString &v);
    double weatherLat() const { return m_weatherLat; }
    void setWeatherLat(double v);
    double weatherLon() const { return m_weatherLon; }
    void setWeatherLon(double v);
    bool weatherFahrenheit() const { return m_weatherFahrenheit; }
    void setWeatherFahrenheit(bool v);

    QString wallpaperPath() const;
    qint64 wallpaperStamp() const { return m_wallpaperStamp; }
    bool hasWallpaper() const;
    double wallpaperDim() const { return m_wallpaperDim; }
    void setWallpaperDim(double v);
    double wallpaperBlur() const { return m_wallpaperBlur; }
    void setWallpaperBlur(double v);
    bool wallpaperParallax() const { return m_wallpaperParallax; }
    void setWallpaperParallax(bool v);
    bool wallpaperTopShade() const { return m_wallpaperTopShade; }
    void setWallpaperTopShade(bool v);
    bool wallpaperNowPlaying() const { return m_wallpaperNowPlaying; }
    void setWallpaperNowPlaying(bool v);

    bool showOngoing() const { return m_showOngoing; }
    void setShowOngoing(bool v);
    bool tourDone() const { return m_tourDone; }
    void setTourDone(bool v);
    bool demoMode() const { return m_demoMode; }
    void setDemoMode(bool v);

    int cutoutX() const { return m_cutout.x(); }
    int cutoutY() const { return m_cutout.y(); }
    int cutoutW() const { return m_cutout.width(); }
    int cutoutH() const { return m_cutout.height(); }
    int cutoutSafeTop() const { return (m_cutout.width() > 0 && m_cutout.height() > 0) ? (m_cutout.y() + m_cutout.height()) : 0; }
    int cornerRadius() const { return m_cornerRadius; }
    int bottomCornerRadius() const { return m_bottomCornerRadius > 0 ? m_bottomCornerRadius : m_cornerRadius; }
    int iconRevision() const { return m_iconRevision; }

    Q_INVOKABLE void syncSystemDisplayMetrics(int cutX, int cutY, int cutW, int cutH, int topCornerR, int bottomCornerR);

    Q_INVOKABLE bool setWallpaperFromFile(const QString &path);
    Q_INVOKABLE void removeWallpaper();
    Q_INVOKABLE QVariantList listGalleryImages() const;
    Q_INVOKABLE QString createBackup() const;
    Q_INVOKABLE QVariantList listBackups() const;
    Q_INVOKABLE bool restoreBackup(const QString &path);
    Q_INVOKABLE QString readChangelog() const;
    Q_INVOKABLE QString artUrl(const QString &name) const;
    Q_INVOKABLE QString fontUrl(const QString &name) const;

signals:
    void changed();
    void iconsChanged();
    void languageChanged();
    void weatherChanged();
    void wallpaperChanged();
    void demoModeChanged();
    void displayMetricsChanged();
    void restored();

private:
    void load();
    void save();
    void detectDisplayCutout();
    void refreshWatcher();

    QFileSystemWatcher m_watcher;
    QTimer m_reloadDebounce;
    bool m_saving = false;
    int m_iconRevision = 1;

    double m_appsScale = 1.0;
    double m_todayScale = 1.0;
    double m_statusBarScale = 1.0;
    double m_switcherScale = 1.0;
    double m_textScale = 1.0;
    double m_iconScale = 1.0;

    QString m_iconStyle = QStringLiteral("n9");
    QString m_iconShape = QStringLiteral("n9");
    QString m_badges = QStringLiteral("count");

    bool m_showOperator = true;
    bool m_systemStatusBar = false;
    bool m_showScrollbars = true;
    QString m_pullDown = QStringLiteral("search");
    bool m_doubleTapSleep = false;
    bool m_haptics = true;
    QString m_language = QStringLiteral("auto");

    int m_switcherLargeMax = 10;
    bool m_livePreviews = true;
    QString m_overviewMode = QStringLiteral("auto"); // "auto" (window -> cover), "cover", "window"
    bool m_overviewHeaders = false;
    bool m_overviewCoverActions = true;

    QString m_weatherMode = QStringLiteral("off");
    QString m_weatherCity;
    double m_weatherLat = 0.0;
    double m_weatherLon = 0.0;
    bool m_weatherFahrenheit = false;

    qint64 m_wallpaperStamp = 0;
    double m_wallpaperDim = 0.4;
    double m_wallpaperBlur = 0.6;
    bool m_wallpaperParallax = true;
    bool m_wallpaperTopShade = true;
    bool m_wallpaperNowPlaying = false;

    bool m_showOngoing = true;
    bool m_tourDone = false;
    bool m_demoMode = false;

    QRect m_cutout;
    int m_cornerRadius = 0;
    int m_bottomCornerRadius = 0;
    QString m_assetsDir;
};

#endif // MEFISH_CONFIG_H
