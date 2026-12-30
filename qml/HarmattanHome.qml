import QtQuick 2.6
import MeFish 1.0
import "components"
import "components/N9Math.js" as N9Math
import "components/N9Strings.js" as S
import "panels"
import "overlays"
import "settings"

// Unified Harmattan Home root component shared by BOTH:
//  1) Standalone Sailfish OS app (StandaloneMain.qml)
//  2) Lipstick System Home (LipstickBridge.qml inside /usr/share/lipstick-jolla-home-qt5)
Item {
    id: root

    property bool lipstickMode: false
    property bool homeActive: true
    property real bottomInset: 0
    property bool ongoingCall: false
    property bool gpsActive: false
    property int hiddenWindowId: 0
    property string hiddenAppKey: ""
    property real transitionZoomOffset: 0.0
    property real transitionScrimOpacity: 0.0
    property var liveWindows: []
    property var liveNotifications: []
    property var liveBadgeCounts: ({})
    property var liveAgenda: []
    property var liveAlarms: []
    property Component liveWindowDelegate: null

    signal requestActivateWindow(int windowId, string appKey)
    signal requestActivateWindowFrom(int windowId, string appKey, real gx, real gy, real gw, real gh, int coverId, string label, string iconUrl, string tint)
    signal requestCloseWindow(int windowId, string appKey)
    signal requestInvokeNotification(int notifId, string key)
    signal requestDismissNotification(int notifId, string key)
    signal requestClearNotifications()
    signal requestTopMenu()
    signal requestReturnToCall()
    signal requestLaunchApp(string key)
    signal requestLaunchAppFrom(string key, real gx, real gy, real gw, real gh, string label, string iconUrl, string tint, string desktopPath)

    function openSettings(sub) { settingsSheet.openMain(sub || ""); }
    function openSettingsPanel(p) { settingsSheet.openPanel(p || ""); }
    function openSearch() { searchOverlay.open(); }
    function snapToOverview() {
        launcherPanel.exitEditMode();
        switcherPanel.exitEditMode();
        eventsPanel.hideToolbar();
        swipeHome.snapTo(1, false);
    }
    function snapToLauncher() {
        if (searchOverlay.isOpen) { searchOverlay.close(); return; }
        launcherPanel.exitEditMode();
        switcherPanel.exitEditMode();
        eventsPanel.hideToolbar();
        if (swipeHome.current !== 0) swipeHome.snapTo(0, true);
        else launcherPanel.scrollToTop(true);
    }

    // Return global (HarmattanHome-coordinate) card rect on Overview for 1:1 edge-swipe fly-in
    function overviewCardRect(windowId, appKey) {
        var r = switcherPanel.cardRectForWindow(windowId, appKey);
        return {
            x: r.x,
            y: root.statusBarH + r.y,
            w: r.w,
            h: r.h,
            radius: r.radius
        };
    }

    onHomeActiveChanged: {
        MeFishSystem.active = homeActive;
        if (!homeActive) {
            searchOverlay.close();
        }
    }

    property double _lastEmptyTapMs: 0
    property real _lastEmptyTapX: 0
    property real _lastEmptyTapY: 0
    function handleEmptyTap(gx, gy) {
        if (!MeFishConfig.doubleTapSleep || searchOverlay.isOpen || settingsSheet.isOpen || tourOverlay.showing || confirmDialog.isOpen) return;
        var now = Date.now();
        var slop = theme.px(80);
        if (_lastEmptyTapMs > 0 && (now - _lastEmptyTapMs) < 350 &&
            Math.abs(gx - _lastEmptyTapX) < slop && Math.abs(gy - _lastEmptyTapY) < slop) {
            _lastEmptyTapMs = 0;
            MeFishSystem.sleepScreen();
        } else {
            _lastEmptyTapMs = now;
            _lastEmptyTapX = gx;
            _lastEmptyTapY = gy;
        }
    }

    N9Theme {
        id: theme
        screenWidth: root.width > 0 ? root.width : 1080
        screenHeight: root.height > 0 ? root.height : 2400
    }

    readonly property real statusBarH: MeFishConfig.systemStatusBar ? Math.max(MeFishConfig.cutoutSafeTop, theme.ipx(36)) : statusBar.barHeight

    Rectangle {
        anchors.fill: parent
        color: "#000000"
    }

    WallpaperLayer {
        id: wallpaperLayer
        anchors.fill: parent
        topH: root.statusBarH + theme.px(110) * MeFishConfig.todayScale
        active: true
        scale: Math.max(1.0, 1.0 + root.transitionZoomOffset * 0.55)
    }

    SwipeHome {
        id: swipeHome
        anchors.fill: parent
        anchors.topMargin: root.statusBarH
        theme: theme
        pagingEnabled: !searchOverlay.isOpen && !settingsSheet.isOpen && !confirmDialog.isOpen
        transformOrigin: Item.Center
        scale: 1.0 + root.transitionZoomOffset

        onOffsetUpdated: {
            wallpaperLayer.blurAmount = N9Math.ringDistance(offset, 2, 3);
            wallpaperLayer.followRing(offset, 3);
        }
        onPageSettled: {
            tourOverlay.onPageChanged(page);
            if (page !== 0) launcherPanel.exitEditMode();
            if (page !== 1) switcherPanel.exitEditMode();
            if (page !== 2) eventsPanel.hideToolbar();
            if (page === 2) eventsPanel.onShown();
        }

        page0: LauncherPanel {
            id: launcherPanel
            theme: theme
            bottomInset: root.bottomInset
            badgeCounts: root.liveBadgeCounts
            hiddenAppKey: root.hiddenAppKey
            onAppLaunchedFrom: {
                if (root.lipstickMode) {
                    root.requestLaunchAppFrom(key, gx, root.statusBarH + gy, gw, gh, label, iconUrl, tint, desktopPath);
                } else {
                    MeFishApps.launchApp(key);
                }
            }
            onSearchRequested: root.openSearch()
            onPullDownTriggered: {
                if (MeFishConfig.pullDown === "search") root.openSearch();
                else if (MeFishConfig.pullDown === "quick_settings") root.requestTopMenu();
            }
            onEmptyTapped: root.handleEmptyTap(gx, gy)
        }

        page1: SwitcherPanel {
            id: switcherPanel
            theme: theme
            bottomInset: root.bottomInset
            lipstickMode: root.lipstickMode
            hiddenWindowId: root.hiddenWindowId
            liveWindows: root.liveWindows
            liveWindowDelegate: root.liveWindowDelegate
            onActivateWindowFrom: {
                if (root.lipstickMode && windowId > 0) {
                    root.requestActivateWindowFrom(windowId, appKey, gx, root.statusBarH + gy, gw, gh, coverId, label, iconUrl, tint);
                }
            }
            onActivateWindow: {
                if (!root.lipstickMode && appKey.length > 0) MeFishApps.launchApp(appKey);
            }
            onCloseWindow: {
                if (root.lipstickMode && windowId > 0) root.requestCloseWindow(windowId, appKey);
                else MeFishApps.closeRecent(appKey);
            }
            onPullDownTriggered: {
                if (MeFishConfig.pullDown === "search") root.openSearch();
                else if (MeFishConfig.pullDown === "quick_settings") root.requestTopMenu();
            }
            onEmptyTapped: root.handleEmptyTap(gx, gy)
        }

        page2: EventsPanel {
            id: eventsPanel
            theme: theme
            bottomInset: root.bottomInset
            lipstickMode: root.lipstickMode
            liveNotifications: root.liveNotifications
            liveAgenda: root.liveAgenda
            liveAlarms: root.liveAlarms
            onScrolled: wallpaperLayer.todayScroll = pos
            onOpenFeeds: root.openSettingsPanel("feed")
            onOpenSettings: root.openSettings("")
            onOpenWeatherSettings: root.openSettings("today")
            onInvokeNotification: root.requestInvokeNotification(notifId, key)
            onDismissNotification: root.requestDismissNotification(notifId, key)
            onClearNotifications: root.requestClearNotifications()
            onPullDownTriggered: {
                if (MeFishConfig.pullDown === "search") root.openSearch();
                else if (MeFishConfig.pullDown === "quick_settings") root.requestTopMenu();
            }
            onEmptyTapped: root.handleEmptyTap(gx, gy)
        }
    }

    // MOverlayStyle#GradientOverlay (10 N9 px fade under status bar)
    Image {
        anchors.left: parent.left
        anchors.right: parent.right
        y: root.statusBarH
        height: theme.ipx(10)
        source: theme.art("n9_gradient")
        fillMode: Image.Stretch
        z: 20
    }

    StatusBar {
        id: statusBar
        theme: theme
        active: root.homeActive
        ongoingCall: root.ongoingCall
        gpsActive: root.gpsActive
        visible: !MeFishConfig.systemStatusBar
        notifier: MeFishFeed.unseen || (root.liveNotifications && root.liveNotifications.length > 0)
        z: 30
        onOpenQuickSettings: {
            if (root.lipstickMode) root.requestTopMenu();
            else root.openSettings("");
        }
        onOpenNotifications: {
            if (MeFishConfig.pullDown === "search") root.openSearch();
            else if (!root.lipstickMode) swipeHome.snapTo(2, true);
        }
        onReturnToCall: root.requestReturnToCall()
    }

    // 3D Z-depth OLED scrim coupling Home with app launch/resume/minimize transitions
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: root.transitionScrimOpacity
        visible: opacity > 0.004
        z: 32
    }

    SearchOverlay {
        id: searchOverlay
        anchors.fill: parent
        theme: theme
        topMarginInset: root.statusBarH
        bottomInset: root.bottomInset
        onAppSelected: {
            if (root.lipstickMode) {
                root.requestLaunchAppFrom(key, root.width * 0.5 - 60, root.height * 0.35, 120, 120, "", "", "#2c3e50", "");
            } else {
                MeFishApps.launchApp(key);
            }
        }
    }

    TourOverlay {
        id: tourOverlay
        anchors.fill: parent
        theme: theme
        topInset: root.statusBarH
        bottomInset: root.bottomInset
        currentPage: swipeHome.current
        onGoToPage: swipeHome.snapTo(page, true)
    }

    SettingsSheet {
        id: settingsSheet
        anchors.fill: parent
        theme: theme
        topInset: root.statusBarH
        bottomInset: root.bottomInset
        onTakeTourRequested: tourOverlay.start()
    }

    N9ConfirmDialog {
        id: confirmDialog
        anchors.fill: parent
        theme: theme
    }

    Connections {
        target: MeFishApps
        onSearchRequested: root.openSearch()
        onUninstallRequested: {
            confirmDialog.ask(
                S.t(MeFishConfig.isZh, "uninstall"),
                S.t(MeFishConfig.isZh, "uninstall_confirm", label),
                S.t(MeFishConfig.isZh, "uninstall"),
                S.t(MeFishConfig.isZh, "cancel"),
                function() { MeFishApps.executeUninstall(key); }
            );
        }
    }

    Component.onCompleted: {
        swipeHome.snapTo(0, false);
        wallpaperLayer.blurAmount = N9Math.ringDistance(0, 2, 3);
        if (!MeFishConfig.tourDone && !MeFishConfig.demoMode && !root.lipstickMode) {
            tourStartTimer.start();
        }
    }

    Timer {
        id: tourStartTimer
        interval: 450
        onTriggered: {
            if (!MeFishConfig.tourDone && !settingsSheet.isOpen && !MeFishConfig.demoMode) {
                tourOverlay.start();
            }
        }
    }
}
