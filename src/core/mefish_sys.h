#ifndef MEFISH_SYS_H
#define MEFISH_SYS_H

#include <QNetworkAccessManager>
#include <QObject>
#include <QString>
#include <QThread>
#include <QTimer>

class MeFishConfig;
struct MeFishSysSnapshot {
    int batteryLevel = 100;
    bool batteryCharging = false;
    int signalLevel = -1;
    QString operatorName;
    QString networkType; // "5G", "4G", "3.5G", "3G", "2.5G", "2G", ""
    bool roaming = false;
    bool wifiConnected = false;
    QString wifiSsid;
    bool mobileDataEnabled = false;
    bool mobileDataConnected = false;
    bool bluetoothEnabled = false;
    bool bluetoothConnected = false;
    bool silentMode = false;
    QString profileName = QStringLiteral("general");
    bool alarmActive = false;
    bool mediaPlaying = false;
    QString mediaTitle;
    QString mediaArtist;
    QString mediaArtUrl;
    bool hookInstalled = false;
    bool lipstickEnabled = false;
    bool shellSwipe = true;
    bool shellTopClose = false;
    bool shellTopMenu = true;
    bool shellBanners = true;
    bool shellVolume = true;
    bool shellLockScreen = true;
    bool shellDock = true;
};
Q_DECLARE_METATYPE(MeFishSysSnapshot)

class MeFishSysWorker : public QObject {
    Q_OBJECT
public:
    explicit MeFishSysWorker(QObject *parent = nullptr);
    ~MeFishSysWorker() override;

public slots:
    void poll();
    void setProfileAsync(const QString &profile);

signals:
    void snapshotReady(const MeFishSysSnapshot &s);

private:
    struct Private;
    Private *d = nullptr;
};

class MeFishSystem : public QObject {
    Q_OBJECT

    Q_PROPERTY(int batteryLevel READ batteryLevel NOTIFY statusChanged)
    Q_PROPERTY(bool batteryCharging READ batteryCharging NOTIFY statusChanged)
    Q_PROPERTY(int signalLevel READ signalLevel NOTIFY statusChanged) // -3 airplane, -2 no sim, -1 none, 0..4 bars
    Q_PROPERTY(QString operatorName READ operatorName NOTIFY statusChanged)
    Q_PROPERTY(QString networkType READ networkType NOTIFY statusChanged)
    Q_PROPERTY(bool roaming READ roaming NOTIFY statusChanged)
    Q_PROPERTY(bool wifiConnected READ wifiConnected NOTIFY statusChanged)
    Q_PROPERTY(QString wifiSsid READ wifiSsid NOTIFY statusChanged)
    Q_PROPERTY(bool wifiActive READ wifiActive NOTIFY statusChanged)
    Q_PROPERTY(bool mobileDataEnabled READ mobileDataEnabled NOTIFY statusChanged)
    Q_PROPERTY(bool mobileDataConnected READ mobileDataConnected NOTIFY statusChanged)
    Q_PROPERTY(bool bluetoothEnabled READ bluetoothEnabled NOTIFY statusChanged)
    Q_PROPERTY(bool bluetoothConnected READ bluetoothConnected NOTIFY statusChanged)
    Q_PROPERTY(bool silentMode READ silentMode NOTIFY statusChanged)
    Q_PROPERTY(QString profileName READ profileName NOTIFY statusChanged)
    Q_PROPERTY(bool alarmActive READ alarmActive NOTIFY statusChanged)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)

    Q_PROPERTY(bool mediaPlaying READ mediaPlaying NOTIFY mediaChanged)
    Q_PROPERTY(QString mediaTitle READ mediaTitle NOTIFY mediaChanged)
    Q_PROPERTY(QString mediaArtist READ mediaArtist NOTIFY mediaChanged)
    Q_PROPERTY(QString nowPlayingWallUrl READ nowPlayingWallUrl NOTIFY mediaChanged)

    Q_PROPERTY(bool lipstickHookInstalled READ lipstickHookInstalled NOTIFY lipstickStateChanged)
    Q_PROPERTY(bool lipstickEnabled READ lipstickEnabled WRITE setLipstickEnabledProp NOTIFY lipstickStateChanged)
    Q_PROPERTY(bool shellSwipe READ shellSwipe WRITE setShellSwipe NOTIFY lipstickStateChanged)
    Q_PROPERTY(bool shellTopClose READ shellTopClose WRITE setShellTopClose NOTIFY lipstickStateChanged)
    Q_PROPERTY(bool shellTopMenu READ shellTopMenu WRITE setShellTopMenu NOTIFY lipstickStateChanged)
    Q_PROPERTY(bool shellBanners READ shellBanners WRITE setShellBanners NOTIFY lipstickStateChanged)
    Q_PROPERTY(bool shellVolume READ shellVolume WRITE setShellVolume NOTIFY lipstickStateChanged)
    Q_PROPERTY(bool shellLockScreen READ shellLockScreen WRITE setShellLockScreen NOTIFY lipstickStateChanged)
    Q_PROPERTY(bool shellDock READ shellDock WRITE setShellDock NOTIFY lipstickStateChanged)

    Q_PROPERTY(bool trackTouch READ trackTouch WRITE setTrackTouch NOTIFY trackTouchChanged)
    Q_PROPERTY(bool watchTopBarTap READ watchTopBarTap WRITE setWatchTopBarTap NOTIFY watchTopBarTapChanged)
    Q_PROPERTY(qreal touchX READ touchX NOTIFY touchChanged)
    Q_PROPERTY(qreal touchY READ touchY NOTIFY touchChanged)
    Q_PROPERTY(bool touchPressed READ touchPressed NOTIFY touchChanged)

public:
    explicit MeFishSystem(MeFishConfig *config, QObject *parent = nullptr);
    ~MeFishSystem() override;
    static MeFishSystem *instance();
    bool eventFilter(QObject *watched, QEvent *event) override;

    int batteryLevel() const { return m_snap.batteryLevel; }
    bool batteryCharging() const { return m_snap.batteryCharging; }
    int signalLevel() const { return m_snap.signalLevel; }
    QString operatorName() const { return m_snap.operatorName; }
    QString networkType() const { return m_snap.networkType; }
    bool roaming() const { return m_snap.roaming; }
    bool wifiConnected() const { return m_snap.wifiConnected; }
    QString wifiSsid() const { return m_snap.wifiSsid; }
    bool wifiActive() const { return m_wifiActive; }
    bool mobileDataEnabled() const { return m_snap.mobileDataEnabled; }
    bool mobileDataConnected() const { return m_snap.mobileDataConnected; }
    bool bluetoothEnabled() const { return m_snap.bluetoothEnabled; }
    bool bluetoothConnected() const { return m_snap.bluetoothConnected; }
    bool silentMode() const { return m_snap.silentMode; }
    QString profileName() const { return m_snap.profileName; }
    bool alarmActive() const { return m_snap.alarmActive; }
    bool active() const { return m_active; }
    void setActive(bool v);

    bool mediaPlaying() const { return m_snap.mediaPlaying; }
    QString mediaTitle() const { return m_snap.mediaTitle; }
    QString mediaArtist() const { return m_snap.mediaArtist; }
    QString nowPlayingWallUrl() const { return m_nowPlayingWallUrl; }

    bool lipstickHookInstalled() const { return m_snap.hookInstalled; }
    bool lipstickEnabled() const { return m_snap.lipstickEnabled; }
    bool shellSwipe() const { return m_snap.shellSwipe; }
    bool shellTopClose() const { return m_snap.shellTopClose; }
    bool shellTopMenu() const { return m_snap.shellTopMenu; }
    bool shellBanners() const { return m_snap.shellBanners; }
    bool shellVolume() const { return m_snap.shellVolume; }
    bool shellLockScreen() const { return m_snap.shellLockScreen; }
    bool shellDock() const { return m_snap.shellDock; }

    void setLipstickEnabledProp(bool on) { setLipstickEnabled(on); }
    void setShellSwipe(bool on);
    void setShellTopClose(bool on);
    void setShellTopMenu(bool on);
    void setShellBanners(bool on);
    void setShellVolume(bool on);
    void setShellLockScreen(bool on);
    void setShellDock(bool on);

    bool trackTouch() const { return m_trackTouch; }
    void setTrackTouch(bool on);
    bool watchTopBarTap() const { return m_watchTopBarTap; }
    void setWatchTopBarTap(bool on);
    qreal touchX() const { return m_touchX; }
    qreal touchY() const { return m_touchY; }
    bool touchPressed() const { return m_touchPressed; }

    Q_INVOKABLE void refreshNow();
    Q_INVOKABLE bool sleepScreen();
    Q_INVOKABLE bool setLipstickEnabled(bool on);
    Q_INVOKABLE bool setLipstickEnabledSync(bool on);
    Q_INVOKABLE void setProfile(const QString &profile);
    Q_INVOKABLE void sendTestNotification(const QString &title, const QString &body);

signals:
    void statusChanged();
    void activeChanged();
    void mediaChanged();
    void lipstickStateChanged();
    void trackTouchChanged();
    void watchTopBarTapChanged();
    void touchChanged();
    void topBarTapped();
    void requestWorkerPoll();
    void requestWorkerSetProfile(const QString &profile);

private slots:
    void applySnapshot(const MeFishSysSnapshot &s);

private:
    void pollTraffic();
    void writeDconfBoolAsync(const QString &key, bool val);
    void updateNowPlayingWall();
    void fetchDeezerArtist(const QString &artist);

    MeFishConfig *m_config = nullptr;
    QNetworkAccessManager m_nam;
    QThread m_workerThread;
    MeFishSysWorker *m_worker = nullptr;
    QTimer m_slowTimer;
    QTimer m_trafficTimer;

    bool m_active = true;
    MeFishSysSnapshot m_snap;

    bool m_wifiActive = false;
    qint64 m_lastWifiBytes = -1;
    qint64 m_wifiActiveUntilMs = 0;

    QString m_nowPlayingWallUrl;
    QString m_lookingUpArtist;

    bool m_trackTouch = false;
    bool m_watchTopBarTap = false;
    bool m_topTapCandidate = false;
    qreal m_topTapStartX = 0.0;
    qreal m_topTapStartY = 0.0;
    qint64 m_topTapStartMs = 0;
    qreal m_touchX = 0.0;
    qreal m_touchY = 0.0;
    bool m_touchPressed = false;
};

#endif // MEFISH_SYS_H
