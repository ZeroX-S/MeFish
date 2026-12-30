#ifndef MEFISH_APPS_H
#define MEFISH_APPS_H

#include <QColor>
#include <QFileSystemWatcher>
#include <QHash>
#include <QImage>
#include <QObject>
#include <QQuickImageProvider>
#include <QSet>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVector>

class MeFishConfig;

struct MeFishAppEntry {
    QString key;          // e.g. "jolla-messages.desktop" or "mefish:search"
    QString desktopPath;
    QString label;        // display label (with user rename / N9 role name applied)
    QString origLabel;    // original .desktop Name
    QString exec;
    QString iconName;     // Icon= value from .desktop
    QString role;         // N9 role if matched, else empty
    QString desktopId;    // stem without .desktop
    QString androidPkg;   // X-apkd-packageName or saildroid package token
    bool removable = false;
    bool isSearch = false;
    bool isDemo = false;
    QString demoArt;      // explicit n9_*.png for demo items
    QColor tint = QColor(48, 56, 68);
};

struct MeFishFolder {
    QString id;
    QString name;
    QStringList appKeys;
};

struct MeFishLauncherItem {
    bool isFolder = false;
    QString key; // app key or folder id
};

class MeFishApps : public QObject {
    Q_OBJECT

    Q_PROPERTY(QVariantList items READ items NOTIFY itemsChanged)
    Q_PROPERTY(QVariantList allApps READ allApps NOTIFY itemsChanged)
    Q_PROPERTY(QVariantList installedApps READ installedApps NOTIFY itemsChanged)
    Q_PROPERTY(QVariantList recentApps READ recentApps NOTIFY recentsChanged)
    Q_PROPERTY(int hiddenCount READ hiddenCount NOTIFY itemsChanged)
    Q_PROPERTY(int renamedCount READ renamedCount NOTIFY itemsChanged)

public:
    explicit MeFishApps(MeFishConfig *config, QObject *parent = nullptr);
    static MeFishApps *instance();

    QVariantList items() const;
    QVariantList allApps() const;
    QVariantList installedApps() const;
    QVariantList recentApps() const;
    int hiddenCount() const;
    int renamedCount() const;

    Q_INVOKABLE void reload();
    Q_INVOKABLE QVariantList searchApps(const QString &query) const;
    Q_INVOKABLE bool launchApp(const QString &key);
    Q_INVOKABLE void launchCalendar();
    Q_INVOKABLE void launchWebSearch(const QString &query);
    Q_INVOKABLE void openUrl(const QString &url);
    Q_INVOKABLE void uninstallApp(const QString &key);
    Q_INVOKABLE bool executeUninstall(const QString &key);

    Q_INVOKABLE void noteOpened(const QString &key);
    Q_INVOKABLE void closeRecent(const QString &key);
    Q_INVOKABLE void closeAllRecents();

    Q_INVOKABLE QString createFolder(const QString &name = QStringLiteral("Folder"));
    Q_INVOKABLE void renameFolder(const QString &folderId, const QString &name);
    Q_INVOKABLE bool deleteFolder(const QString &folderId);
    Q_INVOKABLE void moveItem(int fromIdx, int toIdx);
    Q_INVOKABLE void moveIntoFolder(const QString &appKey, const QString &folderId);
    Q_INVOKABLE void removeFromFolder(const QString &appKey, const QString &folderId, int insertAtMain = -1);
    Q_INVOKABLE void reorderInFolder(const QString &folderId, int fromIdx, int toIdx);

    Q_INVOKABLE bool isAppHidden(const QString &key) const;
    Q_INVOKABLE void setAppHidden(const QString &key, bool hidden);
    Q_INVOKABLE QString customLabelFor(const QString &key) const;
    Q_INVOKABLE void setAppLabel(const QString &key, const QString &name);
    Q_INVOKABLE void syncSystemTitles(const QVariantMap &titles);

    Q_INVOKABLE QVariantMap matchWindowInfo(const QString &desktopFile, const QString &title, const QString &className) const;

    // Used by MeFishIconProvider
    QImage renderIcon(const QString &key, const QString &styleOverride, const QString &shapeOverride, int sizePx) const;
    QImage renderStatusCropped(const QString &artName, int fromX1x) const;

signals:
    void itemsChanged();
    void recentsChanged();
    void searchRequested();
    void uninstallRequested(const QString &key, const QString &label, const QString &desktopId, const QString &androidPkg);

private:
    void scanDesktopFiles();
    void loadLayout();
    void saveLayout() const;
    void applyOrder();
    QString resolveDesktopIconPath(const QString &iconName) const;
    QString n9RoleFor(const QString &desktopId, const QString &exec, const QString &name) const;
    QString n9ArtForRole(const QString &role) const;
    QImage shapeMask(const QString &shape, int size) const;
    QImage applyMask(const QImage &src, const QImage &mask) const;
    QImage fillToSquare(const QImage &src, int size) const;
    QColor computeAverageColor(const QImage &img) const;
    QVariantMap entryToMap(const MeFishAppEntry &e) const;
    QVariantList buildDemoItems() const;
    QVariantList buildDemoRecents() const;

    MeFishConfig *m_config = nullptr;
    QFileSystemWatcher m_watcher;
    QTimer m_rescanTimer;

    QHash<QString, MeFishAppEntry> m_installed;
    QVector<MeFishLauncherItem> m_order;
    QHash<QString, MeFishFolder> m_folders;
    QSet<QString> m_hidden;
    QHash<QString, QString> m_renames;
    QHash<QString, QString> m_systemTitles;
    QStringList m_recents;
    mutable QHash<QString, QColor> m_tintCache;
};

class MeFishIconProvider : public QQuickImageProvider {
public:
    explicit MeFishIconProvider(MeFishApps *apps);
    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;

private:
    MeFishApps *m_apps = nullptr;
};

#endif // MEFISH_APPS_H
