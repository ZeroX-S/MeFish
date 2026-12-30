import QtQuick 2.6
import QtQuick.Window 2.1 as QtWin
import org.nemomobile.lipstick 0.1
import com.jolla.lipstick 0.1
import com.jolla.coveractions 0.1
import Sailfish.Lipstick 1.0
import Nemo.Configuration 1.0
import MeFish 1.0
import "../qml"
import "../qml/components"
import "../qml/components/N9Math.js" as N9Math

// MeFish 2.0 Lipstick System Shell Bridge:
//  - MRU window tracking + phantom headless surface filtering
//  - Hybrid Mode A WindowPixmapItem (real live full window -> automatic SFOS Cover fallback + CoverActionModel pills)
//  - Native Lipstick LauncherFolderModel + activateWindowFor() app launching (sailjail & D-Bus single-instance safe)
//  - 1:1 finger-tracking Edge-Swipe minimize into exact Overview card slot + Icon/Card zoom-launch choreography
//  - Live Sailfish Notifications, Calendar Agenda, Alarms, GPS & Ongoing Voice Call integration.
Item {
    id: bridge

    property Item desktopPage: null
    property Item stockSwitcher: null

    anchors.fill: parent

    ConfigurationValue {
        id: shellSwipeCfg
        key: "/desktop/mefish/shell_swipe"
        defaultValue: true
    }

    ConfigurationValue {
        id: shellLockCfg
        key: "/desktop/mefish/shell_lockscreen"
        defaultValue: true
    }

    N9Haptics { id: haptics }

    property var syncedWindows: []
    property var syncedNotifications: []
    property var syncedBadges: ({})
    property var syncedAgenda: []
    property var syncedAlarms: []
    property var _notifMap: ({})
    property var _mruMap: ({})
    property int _mruCounter: 1
    property bool _wasInApp: false

    // Optional system status objects (created safely so missing optional plugins never break startup)
    property QtObject _locStatus: null
    property QtObject _callState: null
    property QtObject _alarmsModel: null
    property QtObject _calModel: null
    property QtObject _silicaScreenProbe: null

    function syncDisplayCutoutMetrics() {
        if (!_silicaScreenProbe) return;
        try {
            var tc = _silicaScreenProbe.topCutout;
            var cx = tc ? Math.round(tc.x) : 0;
            var cy = tc ? Math.round(tc.y) : 0;
            var cw = tc ? Math.round(tc.width) : 0;
            var ch = tc ? Math.round(tc.height) : 0;
            var tr = Math.round(_silicaScreenProbe.topCornerR || 0);
            var br = Math.round(_silicaScreenProbe.bottomCornerR || 0);
            MeFishConfig.syncSystemDisplayMetrics(cx, cy, cw, ch, tr, br);
        } catch (e) {}
    }

    readonly property QtObject nativeLauncherModel: Lipstick.compositor ? Lipstick.compositor.launcherModel : null

    Connections {
        target: Lipstick.compositor
        onLauncherModelChanged: bridge.syncLocalizedLauncherTitles()
    }

    Connections {
        target: bridge.nativeLauncherModel
        ignoreUnknownSignals: true
        onItemCountChanged: bridge.syncLocalizedLauncherTitles()
    }

    Timer {
        id: titleRetryTimer
        interval: 600
        repeat: false
        onTriggered: bridge.syncLocalizedLauncherTitles()
    }

    function syncLocalizedLauncherTitles() {
        var lm = bridge.nativeLauncherModel;
        if (!lm || lm.itemCount === undefined || lm.itemCount === 0) {
            titleRetryTimer.restart();
            return;
        }
        var m = {};
        var count = 0;
        for (var i = 0; i < lm.itemCount; ++i) {
            var it = lm.get(i);
            if (!it) continue;
            if (it.type === LauncherModel.Folder) {
                for (var j = 0; j < it.itemCount; ++j) {
                    var sub = it.get(j);
                    if (sub && sub.filePath && sub.title) {
                        m[sub.filePath] = sub.title;
                        count++;
                    }
                }
            } else if (it.filePath && it.title) {
                m[it.filePath] = it.title;
                count++;
            }
        }
        if (count > 0) {
            MeFishApps.syncSystemTitles(m);
        }
    }

    function findNativeLauncherItem(desktopPath, appKey) {
        var lm = bridge.nativeLauncherModel;
        if (!lm || lm.itemCount === undefined) return null;
        var targetName = appKey || "";
        for (var i = 0; i < lm.itemCount; ++i) {
            var it = lm.get(i);
            if (!it) continue;
            if (it.type === LauncherModel.Folder) {
                for (var j = 0; j < it.itemCount; ++j) {
                    var sub = it.get(j);
                    if (sub && ((desktopPath && sub.filePath === desktopPath) ||
                                (targetName && sub.filePath && sub.filePath.indexOf("/" + targetName) >= 0))) {
                        return sub;
                    }
                }
            } else {
                if ((desktopPath && it.filePath === desktopPath) ||
                    (targetName && it.filePath && it.filePath.indexOf("/" + targetName) >= 0)) {
                    return it;
                }
            }
        }
        return null;
    }

    function touchMru(wid) {
        if (wid <= 0) return;
        _mruCounter += 1;
        _mruMap[wid] = _mruCounter;
    }

    function rebuildWindows() {
        var raw = [];
        for (var i = 0; i < winObserver.count; ++i) {
            var it = winObserver.itemAt(i);
            if (!it || it.winId <= 0) continue;
            // Filter out phantom headless helper surfaces (no desktop file, no title, no surface class)
            if (it.desktopFile.length === 0 && it.winTitle.length === 0 && it.surfaceClass.length === 0) {
                continue;
            }
            if (it.winItem && it.winItem.surface && it.winItem.surface.size &&
                it.winItem.surface.size.width <= 4 && it.coverId <= 0) {
                continue;
            }
            if (!_mruMap[it.winId]) {
                _mruCounter += 1;
                _mruMap[it.winId] = _mruCounter;
            }
            var matched = MeFishApps.matchWindowInfo(it.desktopFile, it.winTitle, it.surfaceClass);
            raw.push({
                switcherIndex: i,
                windowId: it.winId,
                coverId: it.coverId,
                mruOrder: _mruMap[it.winId] || 0,
                title: it.winTitle,
                label: matched.label || it.winTitle || "App",
                iconUrl: matched.iconUrl || "",
                tint: matched.tint || "#2c3e50",
                key: matched.key || "",
                desktopFile: it.desktopFile,
                running: it.isRunning
            });
        }
        // Sort most-recently-used first (authentic N9 Overview MRU ordering)
        raw.sort(function(a, b) { return b.mruOrder - a.mruOrder; });
        syncedWindows = raw;
    }

    function rebuildNotifications() {
        var list = [];
        var badges = {};
        var nMap = {};
        for (var i = 0; i < notifObserver.count; ++i) {
            var it = notifObserver.itemAt(i);
            if (!it || !it.notifObj) continue;
            var n = it.notifObj;
            var title = (n.summary && n.summary.length > 0) ? n.summary : (n.body || n.appName || "Notification");
            var sub = (n.summary && n.summary.length > 0) ? (n.body || n.appName || "") : (n.appName || "");
            var matched = MeFishApps.matchWindowInfo("", n.appName || "", n.appName || "");
            var iconSrc = "";
            if (n.appIcon && n.appIcon.length > 0) {
                iconSrc = (n.appIcon.indexOf("/") === 0) ? ("file://" + n.appIcon) : ("image://theme/" + n.appIcon);
            } else {
                iconSrc = matched.iconUrl || "";
            }
            var ts = n.timestamp ? n.timestamp.getTime() : Date.now();
            var clearable = !!n.userRemovable;
            var key = "lip:" + n.id;
            nMap[n.id] = n;
            list.push({
                id: n.id,
                key: key,
                title: title,
                subtitle: sub,
                appName: n.appName || "",
                time: ts,
                iconUrl: iconSrc,
                clearable: clearable,
                avatarC1: "",
                avatarC2: "",
                avatarInitial: ""
            });
            if (clearable && matched.desktopId) {
                badges[matched.desktopId] = (badges[matched.desktopId] || 0) + 1;
            }
            if (clearable && matched.key) {
                badges[matched.key] = (badges[matched.key] || 0) + 1;
            }
        }
        _notifMap = nMap;
        syncedNotifications = list;
        syncedBadges = badges;
    }

    function rebuildPim() {
        var alms = [];
        if (_alarmsModel && _alarmsModel.count !== undefined) {
            for (var i = 0; i < _alarmsModel.count && alms.length < 4; ++i) {
                var a = _alarmsModel.get ? _alarmsModel.get(i) : null;
                if (a && a.enabled) {
                    var hh = (a.hour < 10 ? "0" : "") + a.hour;
                    var mm = (a.minute < 10 ? "0" : "") + a.minute;
                    alms.push({ title: a.title || "", timeText: hh + ":" + mm });
                }
            }
        }
        syncedAlarms = alms;
    }

    Timer {
        id: winSyncDebounce
        interval: 35
        repeat: false
        onTriggered: bridge.rebuildWindows()
    }

    Timer {
        id: notifSyncDebounce
        interval: 60
        repeat: false
        onTriggered: bridge.rebuildNotifications()
    }

    Repeater {
        id: winObserver
        model: bridge.stockSwitcher ? bridge.stockSwitcher.model : null
        onCountChanged: winSyncDebounce.restart()
        delegate: Item {
            id: winObsItem
            visible: false
            readonly property int rawWinId: model.window || 0
            property int covPropId: 0
            property int appPropId: 0
            readonly property int winId: (rawWinId > 0 && appPropId > 0) ? appPropId : rawWinId
            readonly property int coverId: covPropId > 0 ? covPropId : ((appPropId > 0 && rawWinId !== appPropId) ? rawWinId : 0)
            readonly property bool isRunning: model.running === undefined ? (winId > 0) : (!!model.running || winId > 0)
            readonly property string winTitle: (model.launcherItem && model.launcherItem.title)
                ? model.launcherItem.title : (model.title || "")
            readonly property string desktopFile: (model.launcherItem && model.launcherItem.filePath)
                ? model.launcherItem.filePath : ""
            readonly property var winItem: winId > 0 ? Lipstick.compositor.windowForId(winId) : null
            readonly property string surfaceClass: (winItem && winItem.surface && winItem.surface.className)
                ? winItem.surface.className : ""

            WindowProperty {
                windowId: winObsItem.rawWinId
                property: "SAILFISH_COVER_WINDOW"
                onValueChanged: {
                    winObsItem.covPropId = value ? Number(value) : 0;
                    winSyncDebounce.restart();
                }
            }

            WindowProperty {
                windowId: winObsItem.rawWinId
                property: "SAILFISH_APPLICATION_WINDOW"
                onValueChanged: {
                    winObsItem.appPropId = value ? Number(value) : 0;
                    if (winObsItem.winId > 0) bridge.touchMru(winObsItem.winId);
                    winSyncDebounce.restart();
                }
            }

            onWinIdChanged: {
                if (winId > 0) bridge.touchMru(winId);
                winSyncDebounce.restart();
            }
            onWinTitleChanged: winSyncDebounce.restart()
            onIsRunningChanged: winSyncDebounce.restart()
            Component.onCompleted: {
                if (winId > 0) bridge.touchMru(winId);
                winSyncDebounce.restart();
            }
            Component.onDestruction: winSyncDebounce.restart()
        }
    }

    JollaNotificationListModel {
        id: lipstickNotifModel
    }

    Repeater {
        id: notifObserver
        model: lipstickNotifModel
        onCountChanged: notifSyncDebounce.restart()
        delegate: Item {
            visible: false
            readonly property QtObject notifObj: modelData
            Component.onCompleted: notifSyncDebounce.restart()
            Component.onDestruction: notifSyncDebounce.restart()
        }
    }

    // Hybrid Mode A Live Wayland Surface + Automatic SFOS Cover Fallback + CoverActionModel Pills!
    Component {
        id: livePixmapComp
        Item {
            id: pixWrap
            property int windowId: 0
            property int coverId: 0
            property real cornerRadius: 12
            property string overviewMode: "auto" // "auto" (live window -> SFOS cover), "cover", "window"
            property bool showActions: true

            readonly property Item winObj: pixWrap.windowId > 0 ? Lipstick.compositor.windowForId(pixWrap.windowId) : null
            readonly property Item coverObj: pixWrap.coverId > 0 ? Lipstick.compositor.windowForId(pixWrap.coverId) : null
            readonly property int winVisibility: (winObj && winObj.surface) ? winObj.surface.visibility : QtWin.Window.Hidden
            readonly property int appRotation: (winObj && winObj.surface)
                ? QtWin.Screen.angleBetween(QtWin.Screen.primaryOrientation, winObj.surface.contentOrientation)
                : 0

            // Ensure minimized Wayland surfaces stay in Window.Minimized (actively composited) rather than Window.Hidden
            function ensureSurfaceActive() {
                if (coverObj && coverObj.surface) {
                    if (coverObj.surface.visibility === QtWin.Window.Hidden) {
                        coverObj.surface.visibility = QtWin.Window.Minimized;
                    }
                } else if (winObj && winObj.userData) {
                    if (winObj.userData.coverVisibility === QtWin.Window.Hidden) {
                        winObj.userData.coverVisibility = QtWin.Window.Minimized;
                    }
                }
            }
            onWinObjChanged: ensureSurfaceActive()
            onCoverObjChanged: ensureSurfaceActive()
            Component.onCompleted: ensureSurfaceActive()

            // A main window is genuinely live & displayable only when its surface is NOT Window.Hidden
            // (Native Sailfish Silica apps with SAILFISH_COVER_WINDOW have their main window set to Window.Hidden by WindowWrapper.qml
            //  and actively paint their Cover surface instead, whereas Android/SailDroid & non-cover Linux apps stay Window.Minimized!)
            readonly property bool appValid: pixWrap.windowId > 0 && winObj !== null && winObj.surface !== null &&
                                             winVisibility !== QtWin.Window.Hidden &&
                                             appPix.hasPixmap && appPix.windowSize.width > 16 && appPix.windowSize.height > 16
            readonly property bool coverValid: pixWrap.coverId > 0 && coverObj !== null && coverObj.surface !== null &&
                                               coverPix.hasPixmap && coverPix.windowSize.width > 8 && coverPix.windowSize.height > 8

            readonly property bool useCover: {
                if (pixWrap.overviewMode === "cover") return coverValid;
                if (pixWrap.overviewMode === "window") return false;
                // Choice A ("auto"): display real live application window whenever available; fallback to SFOS Cover card otherwise!
                return !appValid && coverValid;
            }
            readonly property bool useApp: {
                if (pixWrap.overviewMode === "cover") return !coverValid && appValid;
                return !useCover && appValid;
            }
            readonly property bool hasLivePixmap: useApp || useCover
            readonly property bool actionsVisible: pixWrap.showActions && cardCoverActions.count > 0

            // 1. Live Full Application Window (Android / SailDroid / Linux apps, rotation-aware & clamp-safe!)
            WindowPixmapItem {
                id: appPix
                width: pixWrap.appRotation % 180 === 0 ? pixWrap.width : pixWrap.height
                height: pixWrap.appRotation % 180 === 0 ? pixWrap.height : pixWrap.width
                anchors.centerIn: parent
                windowId: (pixWrap.winObj && pixWrap.winObj.surface && pixWrap.winVisibility !== QtWin.Window.Hidden) ? pixWrap.windowId : 0
                radius: pixWrap.cornerRadius
                smooth: true
                visible: pixWrap.useApp
                rotation: pixWrap.appRotation

                readonly property real fitXScale: (windowSize.width > 0 && windowSize.height > 0 && width > 0 && height > 0)
                    ? Math.min(1.0, (windowSize.height / windowSize.width) / (height / width)) : 1.0
                readonly property real fitYScale: (windowSize.width > 0 && windowSize.height > 0 && width > 0 && height > 0)
                    ? Math.min(1.0, (windowSize.width / windowSize.height) / (width / height)) : 1.0
                readonly property real topCutSkip: (MeFishConfig.cutoutSafeTop > 0 && rotation === 0 && windowSize.height >= QtWin.Screen.height * 0.9)
                    ? (MeFishConfig.cutoutSafeTop / windowSize.height) : 0.0

                xScale: fitXScale
                yScale: fitYScale
                xOffset: rotation === 180 ? (-xScale + 1.0) : 0.0
                // Strictly clamp yOffset <= (1.0 - yScale) so UV never exceeds 1.0 (eliminates bottom GL_CLAMP_TO_EDGE pixel smearing!)
                yOffset: rotation === 90 ? (-yScale + 1.0) : Math.max(0.0, Math.min(topCutSkip, 1.0 - yScale))
            }

            // 2. Native Sailfish OS Silica Cover Fallback (100% uncropped PreserveAspectFit + frosted CoverBackground!)
            Item {
                id: coverStage
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: actionPill.visible ? actionPill.top : parent.bottom
                anchors.bottomMargin: actionPill.visible ? Math.round(parent.width * 0.02) : 0
                visible: pixWrap.useCover

                WindowPixmapItem {
                    id: coverPix
                    readonly property real covAspect: (windowSize.width > 0 && windowSize.height > 0)
                        ? (windowSize.height / windowSize.width) : 1.285
                    readonly property real fitW: (coverStage.width * covAspect <= coverStage.height)
                        ? coverStage.width : Math.max(1, coverStage.height / covAspect)
                    readonly property real fitH: Math.max(1, fitW * covAspect)

                    width: Math.round(fitW)
                    height: Math.round(fitH)
                    anchors.centerIn: parent
                    windowId: pixWrap.coverId
                    radius: pixWrap.cornerRadius
                    smooth: true
                    xScale: 1.0
                    yScale: 1.0
                }
            }

            CoverActionModel {
                id: cardCoverActions
                window: pixWrap.windowId
            }

            // Sleek frosted bottom Cover Actions bar (Play/Pause, Next, Search, New Tab, Stopwatch...)
            Rectangle {
                id: actionPill
                visible: pixWrap.actionsVisible
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: Math.max(6, Math.round(parent.width * 0.04))
                height: Math.max(54, Math.round(parent.width * 0.21))
                radius: height * 0.5
                color: "#CC121418"
                border.width: 1
                border.color: "#38FFFFFF"
                z: 10

                Row {
                    anchors.fill: parent
                    Repeater {
                        model: cardCoverActions
                        delegate: Item {
                            width: parent.width / Math.max(1, cardCoverActions.count)
                            height: parent.height

                            Rectangle {
                                anchors.fill: parent
                                radius: parent.height * 0.5
                                color: actMa.pressed ? "#384591FF" : "transparent"
                            }

                            Image {
                                anchors.centerIn: parent
                                width: Math.round(parent.height * 0.56)
                                height: width
                                sourceSize.width: width
                                sourceSize.height: width
                                source: model.iconSource || ""
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }

                            MouseArea {
                                id: actMa
                                anchors.fill: parent
                                onClicked: {
                                    haptics.tick();
                                    cardCoverActions.trigger(model.id);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Track MRU & return-from-app state
    Connections {
        target: Lipstick.compositor
        onTopmostWindowIdChanged: {
            if (Lipstick.compositor.topmostWindowId > 0) {
                bridge.touchMru(Lipstick.compositor.topmostWindowId);
                winSyncDebounce.restart();
            }
        }
        onHomeActiveChanged: {
            if (!Lipstick.compositor.homeActive) {
                if (Lipstick.compositor.appLayer && Lipstick.compositor.appLayer.window) {
                    bridge._wasInApp = true;
                }
            } else if (bridge._wasInApp) {
                bridge._wasInApp = false;
                winSyncDebounce.restart();
                if (bridge.syncedWindows.length > 0 && !edgeSwipeFly.isTopClose) {
                    harmattanHome.snapToOverview();
                }
            }
        }
    }

    function metaForWindowId(wid) {
        if (wid <= 0) return null;
        for (var i = 0; i < bridge.syncedWindows.length; ++i) {
            if (bridge.syncedWindows[i].windowId === wid) {
                return bridge.syncedWindows[i];
            }
        }
        var w = Lipstick.compositor ? Lipstick.compositor.windowForId(wid) : null;
        var title = w ? (w.title || "") : "";
        var cls = (w && w.surface) ? (w.surface.className || "") : "";
        return MeFishApps.matchWindowInfo("", title, cls);
    }

    // Official Nokia N9 Motion Guide 2.1 3D Z-depth Home choreography:
    //  - Edge-Swipe Minimize / Top-Close (iSwipe): Home scales UP 1:1 from 0.86 -> 1.0 & brightens from 0.30 -> 1.0!
    //  - Launcher Icon Launch: Home gently recedes 1.0 -> 0.88 & dims 0.0 -> 0.48!
    //  - Overview Card Restore: Overview gently expands 1.0 -> 1.075 & dims 0.0 -> 0.65!
    readonly property real homeDepthScaleOffset: {
        if (!shellSwipeCfg.value) return 0.0;
        if (transitionStage.active) {
            return 0.075 * transitionStage.homeDepthProgress;
        }
        if (edgeSwipeFly.active) {
            var prog = edgeSwipeFly.landingCommitted
                ? (edgeSwipeFly.relHomeP + (1.0 - edgeSwipeFly.relHomeP) * edgeSwipeFly.landP)
                : edgeSwipeFly.dragNorm;
            return -0.14 * (1.0 - prog);
        }
        if (quickLaunchOverlay.suppressAppLayer) {
            return -0.14 * (1.0 - quickLaunchOverlay.homeLiftProgress);
        }
        return 0.0;
    }
    readonly property real homeDepthScrim: {
        if (!shellSwipeCfg.value) return 0.0;
        if (transitionStage.active) {
            return transitionStage.homeDimProgress;
        }
        if (edgeSwipeFly.active) {
            var prog = edgeSwipeFly.landingCommitted
                ? (edgeSwipeFly.relHomeP + (1.0 - edgeSwipeFly.relHomeP) * edgeSwipeFly.landP)
                : edgeSwipeFly.dragNorm;
            return 0.68 * (1.0 - prog);
        }
        if (quickLaunchOverlay.suppressAppLayer) {
            return 0.68 * (1.0 - quickLaunchOverlay.homeLiftProgress);
        }
        return 0.0;
    }

    HarmattanHome {
        id: harmattanHome
        anchors.fill: parent
        opacity: 1.0
        lipstickMode: true
        homeActive: Lipstick.compositor.homeActive
        bottomInset: Math.round(MeFishConfig.bottomCornerRadius * 0.35)
        ongoingCall: bridge._callState ? (bridge._callState.state === "active") : false
        gpsActive: bridge._locStatus ? !!bridge._locStatus.enabled : false
        hiddenWindowId: edgeSwipeFly.active
            ? edgeSwipeFly.activeWinId
            : (quickLaunchOverlay.suppressAppLayer
                ? quickLaunchOverlay.liftingWinId
                : (edgeSwipeFly.recentlyTopClosedWinId > 0
                    ? edgeSwipeFly.recentlyTopClosedWinId
                    : ((transitionStage.active && transitionStage.mode === "card") ? transitionStage.targetWinId : 0)))
        hiddenAppKey: (transitionStage.active && transitionStage.mode === "icon") ? transitionStage.launchingKey : ""
        transitionZoomOffset: bridge.homeDepthScaleOffset
        transitionScrimOpacity: bridge.homeDepthScrim
        liveWindows: bridge.syncedWindows
        liveNotifications: bridge.syncedNotifications
        liveBadgeCounts: bridge.syncedBadges
        liveAgenda: bridge.syncedAgenda
        liveAlarms: bridge.syncedAlarms
        liveWindowDelegate: livePixmapComp

        onRequestActivateWindowFrom: {
            var isRunning = false;
            var dPath = "";
            for (var i = 0; i < bridge.syncedWindows.length; ++i) {
                if (bridge.syncedWindows[i].windowId === windowId) {
                    isRunning = !!bridge.syncedWindows[i].running;
                    dPath = bridge.syncedWindows[i].desktopFile || "";
                    break;
                }
            }
            if (windowId > 0 && isRunning) {
                bridge.touchMru(windowId);
                if (shellSwipeCfg.value) {
                    var cr = harmattanHome.overviewCardRect(windowId, appKey);
                    transitionStage.startCardResume(
                        appKey, windowId, coverId,
                        gx, gy, gw, gh, cr.radius,
                        label, iconUrl, tint,
                        MeFishConfig.overviewHeaders
                    );
                }
                if (bridge.stockSwitcher) {
                    if (bridge.stockSwitcher.minimizeLaunchingWindows) bridge.stockSwitcher.minimizeLaunchingWindows();
                    if (bridge.stockSwitcher.checkMinimized) bridge.stockSwitcher.checkMinimized(windowId);
                }
                Lipstick.compositor.windowToFront(windowId);
            } else if (appKey.length > 0 || dPath.length > 0) {
                bridge.launchOrRaiseApp(appKey, dPath, gx, gy, gw, gh, label, iconUrl, tint);
            }
        }

        onRequestActivateWindow: {
            if (windowId > 0 && !transitionStage.active) {
                bridge.touchMru(windowId);
                if (bridge.stockSwitcher) {
                    if (bridge.stockSwitcher.minimizeLaunchingWindows) bridge.stockSwitcher.minimizeLaunchingWindows();
                    if (bridge.stockSwitcher.checkMinimized) bridge.stockSwitcher.checkMinimized(windowId);
                }
                Lipstick.compositor.windowToFront(windowId);
            }
        }

        onRequestCloseWindow: {
            if (windowId <= 0) return;
            if (bridge.stockSwitcher && bridge.stockSwitcher._coverForWindow) {
                var covItem = bridge.stockSwitcher._coverForWindow(windowId);
                if (covItem && covItem.close) {
                    covItem.close();
                    winSyncDebounce.restart();
                    return;
                }
            }
            var w = Lipstick.compositor.windowForId(windowId);
            var idx = -1;
            var covId = 0;
            for (var i = 0; i < bridge.syncedWindows.length; ++i) {
                if (bridge.syncedWindows[i].windowId === windowId) {
                    idx = bridge.syncedWindows[i].switcherIndex;
                    covId = bridge.syncedWindows[i].coverId || 0;
                    break;
                }
            }
            if (w && w.surface) {
                if (Lipstick.compositor.windowsBeingClosed !== undefined) {
                    Lipstick.compositor.windowsBeingClosed = Lipstick.compositor.windowsBeingClosed.concat([w.userData]);
                }
                var cov = covId > 0 ? Lipstick.compositor.windowForId(covId) : null;
                if (cov && cov.surface && cov.surface.windowProperties &&
                    cov.surface.windowProperties.CATEGORY === "silica-cover") {
                    cov.surface.destroySurface();
                } else {
                    if (w.surface.visibility === QtWin.Window.Hidden) {
                        w.surface.visibility = QtWin.Window.Minimized;
                    }
                    w.surface.destroySurface();
                }
            }
            if (idx >= 0 && bridge.stockSwitcher && bridge.stockSwitcher.model) {
                bridge.stockSwitcher.model.remove(idx);
            }
            winSyncDebounce.restart();
        }

        onRequestLaunchAppFrom: {
            bridge.launchOrRaiseApp(key, desktopPath, gx, gy, gw, gh, label, iconUrl, tint);
        }

        onRequestLaunchApp: {
            bridge.launchOrRaiseApp(key, "", bridge.width * 0.5 - 60, bridge.height * 0.5 - 60, 120, 120, "", "", "#2c3e50");
        }

        onRequestInvokeNotification: {
            var n = bridge._notifMap[notifId];
            if (n) n.actionInvoked("default");
        }

        onRequestDismissNotification: {
            var n = bridge._notifMap[notifId];
            if (n) {
                n.removeRequested();
                notifSyncDebounce.restart();
            }
        }

        onRequestClearNotifications: {
            lipstickNotifModel.clearRequested();
            notifSyncDebounce.restart();
        }

        onRequestTopMenu: {
            if (Lipstick.compositor.topMenuLayer) {
                Lipstick.compositor.powerKeyPressed = false;
                Lipstick.compositor.topMenuLayer.show();
            }
        }

        onRequestReturnToCall: {
            bridge.launchOrRaiseApp("voicecall-ui.desktop", "/usr/share/applications/voicecall-ui.desktop",
                                    bridge.width * 0.5 - 60, 40, 120, 60, "Call", "", "#46A026");
        }
    }

    function findRunningWindowEntry(key, fallbackKey) {
        for (var i = 0; i < bridge.syncedWindows.length; ++i) {
            var sw = bridge.syncedWindows[i];
            if (sw.windowId > 0 && (sw.key === key || (fallbackKey && fallbackKey.length > 0 && sw.key === fallbackKey))) {
                return sw;
            }
        }
        return null;
    }

    // Coordinated launch entry point for Quick Launch Dock & Lock Screen Quick Launch!
    function launchFromExternalRect(key, fallbackKey, gx, gy, gw, gh, label, iconUrl, tint) {
        var curAppW = (Lipstick.compositor && Lipstick.compositor.appLayer) ? Lipstick.compositor.appLayer.window : null;
        var curAppWinId = (!Lipstick.compositor.homeActive && Lipstick.compositor.appLayer.exposed && curAppW && curAppW.window)
            ? (curAppW.window.windowId || 0) : 0;

        var targetSw = bridge.findRunningWindowEntry(key, fallbackKey);
        if (curAppWinId > 0 && targetSw && targetSw.windowId === curAppWinId) {
            // Already viewing this exact foreground app!
            return;
        }

        var nativeItem = bridge.findNativeLauncherItem("", key);
        if (!nativeItem && fallbackKey && fallbackKey.length > 0) {
            nativeItem = bridge.findNativeLauncherItem("", fallbackKey);
        }
        var effectiveKey = (targetSw && targetSw.key) ? targetSw.key : key;

        // Case A: Foreground App-A -> App-B Harmattan 2-Card Deck Switch (zero Home flash!)
        if (curAppWinId > 0) {
            if (targetSw && targetSw.windowId > 0) {
                bridge.touchMru(targetSw.windowId);
                if (shellSwipeCfg.value) {
                    transitionStage.startDeckSwitch(
                        curAppWinId, targetSw.windowId, effectiveKey,
                        label || targetSw.label, iconUrl || targetSw.iconUrl, tint || targetSw.tint
                    );
                }
                if (bridge.stockSwitcher) {
                    if (bridge.stockSwitcher.minimizeLaunchingWindows) bridge.stockSwitcher.minimizeLaunchingWindows();
                    if (bridge.stockSwitcher.checkMinimized) bridge.stockSwitcher.checkMinimized(targetSw.windowId);
                }
                Lipstick.compositor.windowToFront(targetSw.windowId);
                return;
            }
            if (shellSwipeCfg.value) {
                transitionStage.startDeckSwitch(curAppWinId, 0, effectiveKey, label, iconUrl, tint);
            }
            if (nativeItem) {
                MeFishApps.noteOpened(effectiveKey);
                if (bridge.stockSwitcher && bridge.stockSwitcher.activateWindowFor) {
                    bridge.stockSwitcher.activateWindowFor(nativeItem);
                    return;
                }
                nativeItem.launchApplication();
                return;
            }
            MeFishApps.launchApp(effectiveKey);
            return;
        }

        // Case B: From Home or Lock Screen -> Shared-element Squircle Icon Morph from exact Dock slot!
        bridge.launchOrRaiseApp(effectiveKey, nativeItem ? nativeItem.filePath : "", gx, gy, gw, gh, label, iconUrl, tint);
    }

    function launchOrRaiseApp(key, desktopPath, gx, gy, gw, gh, label, iconUrl, tint) {
        if (key.indexOf("harbour-mefish") >= 0) {
            harmattanHome.openSettings("");
            return;
        }
        var sw = bridge.findRunningWindowEntry(key, "");
        if (sw && sw.windowId > 0) {
            bridge.touchMru(sw.windowId);
            if (shellSwipeCfg.value) {
                transitionStage.startIconLaunch(
                    key, sw.windowId, sw.coverId || 0,
                    gx, gy, gw, gh,
                    label || sw.label, iconUrl || sw.iconUrl, tint || sw.tint
                );
            }
            if (bridge.stockSwitcher) {
                if (bridge.stockSwitcher.minimizeLaunchingWindows) bridge.stockSwitcher.minimizeLaunchingWindows();
                if (bridge.stockSwitcher.checkMinimized) bridge.stockSwitcher.checkMinimized(sw.windowId);
            }
            Lipstick.compositor.windowToFront(sw.windowId);
            return;
        }
        if (shellSwipeCfg.value) {
            transitionStage.startIconLaunch(key, 0, 0, gx, gy, gw, gh, label, iconUrl, tint);
        }
        var nativeItem = bridge.findNativeLauncherItem(desktopPath, key);
        if (nativeItem) {
            MeFishApps.noteOpened(key);
            if (bridge.stockSwitcher && bridge.stockSwitcher.activateWindowFor) {
                bridge.stockSwitcher.activateWindowFor(nativeItem);
                return;
            }
            nativeItem.launchApplication();
            return;
        }
        MeFishApps.launchApp(key);
    }

    function prepareOverviewForBottomLift(winId) {
        if (winId > 0) {
            bridge.touchMru(winId);
            harmattanHome.snapToOverview();
        }
    }

    // Entry point for N9 Bottom-Edge Fast Swipe-Up Minimize (from HarmattanQuickLaunch)!
    function triggerBottomMinimize(winId, startLiftPx) {
        if (winId <= 0) return false;
        if (!shellSwipeCfg.value) {
            bridge.touchMru(winId);
            harmattanHome.snapToOverview();
            if (Lipstick.compositor && Lipstick.compositor.homeLayer && Lipstick.compositor.homeLayer.window) {
                Lipstick.compositor.setCurrentWindow(Lipstick.compositor.homeLayer.window);
            }
            return true;
        }
        return edgeSwipeFly.startBottomMinimize(winId, startLiftPx || 0);
    }

    // =========================================================================
    // 1. PIXEL-ACCURATE 4-EDGE HARMATTAN SWIPE ENGINE (Motion Guide 2.1!)
    //  - Left / Right bezel (peekingLayer): 1:1 horizontal peel + 24px shadow -> 260ms OutQuint Overview card landing
    //  - Top bezel in app (appLayer): 1:1 vertical slide-down + subtle close dim -> 250ms OutQuint slide-off-bottom close!
    //  - Bottom bezel fast flick in app (triggerBottomMinimize): upward glide -> 260ms OutQuint Overview card landing!
    // =========================================================================
    Item {
        id: edgeSwipeFly
        anchors.fill: parent
        z: 120

        N9Theme {
            id: esTheme
            screenWidth: bridge.width > 0 ? bridge.width : 1080
            screenHeight: bridge.height > 0 ? bridge.height : 2400
        }

        readonly property Item peekLayerObj: Lipstick.compositor ? Lipstick.compositor.peekingLayer : null
        readonly property Item appLayerObj: Lipstick.compositor ? Lipstick.compositor.appLayer : null
        readonly property bool appOverlayClear: !!(Lipstick.compositor
            && Lipstick.compositor.appLayer.exposed
            && !Lipstick.compositor.launcherLayer.exposed
            && !Lipstick.compositor.topMenuLayer.exposed
            && !Lipstick.compositor.alarmLayer.exposed
            && !Lipstick.compositor.dialogLayer.exposed
            && !Lipstick.compositor.cameraLayer.exposed
            && !Lipstick.compositor.lockScreenLayer.exposed)

        readonly property bool rawSidePeekLive: !!shellSwipeCfg.value && peekLayerObj !== null
            && (peekLayerObj.peeking || peekLayerObj.closing)
            && appOverlayClear
        readonly property bool rawTopCloseLive: !!shellSwipeCfg.value && appLayerObj !== null
            && (appLayerObj.peeking || appLayerObj.closing)
            && appOverlayClear
        readonly property bool rawPeekLive: rawSidePeekLive || rawTopCloseLive

        readonly property bool active: (rawPeekLive || landingCommitted) && activeWinId > 0
        readonly property real leftPx: (peekLayerObj && peekLayerObj.mefishPeekLeft !== undefined) ? peekLayerObj.mefishPeekLeft : 0
        readonly property real rightPx: (peekLayerObj && peekLayerObj.mefishPeekRight !== undefined) ? peekLayerObj.mefishPeekRight : 0
        readonly property real topPx: {
            var aTop = (appLayerObj && appLayerObj.mefishPeekTop !== undefined) ? appLayerObj.mefishPeekTop : 0;
            var pTop = (peekLayerObj && peekLayerObj.mefishPeekTop !== undefined) ? peekLayerObj.mefishPeekTop : 0;
            return Math.max(aTop, pTop);
        }

        property int activeWinId: 0
        property int activeCoverId: 0
        property string activeLabel: ""
        property string activeIcon: ""
        property int sideDir: 1       // +1 = left->right, -1 = right->left, 0 = bottom-up
        property bool isTopClose: false
        property bool isBottomSwipe: false
        property bool hapticFired: false
        property bool landingCommitted: false
        property real landP: 0.0

        // Target Overview card rect
        property real dstX: 32
        property real dstY: 160
        property real dstW: 486
        property real dstH: 828
        property real dstR: 14

        // Captured geometry at exact moment finger releases past commit threshold
        property real relX: 0
        property real relY: 0
        property real relW: 1080
        property real relH: bridge.height > 0 ? bridge.height : 2400
        property real relR: 0
        property real relP: 0
        property real relHomeP: 0.25

        readonly property real sideDragPx: sideDir >= 0 ? leftPx : rightPx
        readonly property real dragNorm: isTopClose
            ? N9Math.clamp(topPx / Math.max(1, bridge.height * 0.50), 0.0, 1.0)
            : N9Math.clamp(sideDragPx / Math.max(1, bridge.width * 0.72), 0.0, 1.0)
        readonly property real dragP: dragNorm
        readonly property real visualProgress: landingCommitted ? landP : (isTopClose ? dragP : 0.0)
        readonly property real bezelR: esTheme.px(10)

        function startBottomMinimize(winId, liftPx) {
            if (winId <= 0) return false;
            if (transitionStage.active) transitionStage.abortImmediate();
            landAnim.stop();
            activeWinId = winId;
            var meta = bridge.metaForWindowId(winId);
            activeCoverId = meta ? (meta.coverId || 0) : 0;
            activeLabel = meta ? (meta.label || meta.title || "") : "";
            activeIcon = meta ? (meta.iconUrl || "") : "";
            isTopClose = false;
            isBottomSwipe = true;
            sideDir = 0;

            bridge.touchMru(winId);
            harmattanHome.snapToOverview();
            var r = harmattanHome.overviewCardRect(winId, meta ? (meta.key || "") : "");
            dstX = r.x; dstY = r.y; dstW = r.w; dstH = r.h; dstR = r.radius;

            relX = 0;
            relY = -Math.min(bridge.height * 0.88, Math.max(0, liftPx));
            relW = bridge.width;
            relH = bridge.height;
            relR = bezelR * N9Math.clamp(liftPx / Math.max(1, esTheme.ipx(36)), 0.0, 1.0);
            relP = 0.0;
            relHomeP = N9Math.clamp(liftPx / Math.max(1, bridge.height * 0.42), 0.12, 0.92);
            landP = 0.0;
            landingCommitted = true;
            if (appLayerObj && appLayerObj.mefishHoldPeekHidden !== undefined) {
                appLayerObj.mefishHoldPeekHidden = true;
            }
            if (Lipstick.compositor && Lipstick.compositor.homeLayer && Lipstick.compositor.homeLayer.window) {
                Lipstick.compositor.setCurrentWindow(Lipstick.compositor.homeLayer.window);
            }
            landAnim.duration = 265;
            landAnim.restart();
            return true;
        }

        function commitLanding(fromTopClose) {
            if (activeWinId <= 0 || landingCommitted) return;
            isTopClose = !!fromTopClose;
            isBottomSwipe = false;
            relX = flyRect.x;
            relY = flyRect.y;
            relW = flyRect.width;
            relH = flyRect.height;
            relR = flyRect.radius;
            relP = dragP;
            relHomeP = dragNorm;
            if (!isTopClose) {
                var r = harmattanHome.overviewCardRect(activeWinId, "");
                dstX = r.x; dstY = r.y;
                dstW = r.w; dstH = r.h; dstR = r.radius;
            }
            landP = 0.0;
            landingCommitted = true;
            if (peekLayerObj && peekLayerObj.mefishHoldPeekHidden !== undefined) {
                peekLayerObj.mefishHoldPeekHidden = true;
            }
            if (appLayerObj && appLayerObj.mefishHoldPeekHidden !== undefined) {
                appLayerObj.mefishHoldPeekHidden = true;
            }
            landAnim.duration = isTopClose ? 250 : 265;
            landAnim.restart();
        }

        onRawPeekLiveChanged: {
            if (rawPeekLive && !landingCommitted) {
                if (transitionStage.active) transitionStage.abortImmediate();
                var appW = Lipstick.compositor.appLayer.window;
                var wid = (appW && appW.window) ? appW.window.windowId : Lipstick.compositor.topmostWindowId;
                activeWinId = wid || 0;
                hapticFired = false;
                isBottomSwipe = false;

                var pf = peekLayerObj ? peekLayerObj.peekFilter : null;
                var apf = appLayerObj ? appLayerObj.peekFilter : null;
                isTopClose = rawTopCloseLive || !!(apf && apf.topActive) || !!(pf && pf.topActive && !pf.leftActive && !pf.rightActive);
                sideDir = (pf && pf.rightActive) ? -1 : 1;

                var meta = bridge.metaForWindowId(activeWinId);
                activeCoverId = meta ? (meta.coverId || 0) : 0;
                activeLabel = meta ? (meta.label || meta.title || "") : "";
                activeIcon = meta ? (meta.iconUrl || "") : "";

                if (!isTopClose && activeWinId > 0) {
                    bridge.touchMru(activeWinId);
                    harmattanHome.snapToOverview();
                    var r = harmattanHome.overviewCardRect(activeWinId, meta ? (meta.key || "") : "");
                    dstX = r.x; dstY = r.y; dstW = r.w; dstH = r.h; dstR = r.radius;
                }
            } else if (!rawPeekLive && !landingCommitted) {
                activeWinId = 0;
                activeCoverId = 0;
                isTopClose = false;
                isBottomSwipe = false;
                hapticFired = false;
            }
        }

        // Update gesture axis dynamically if PeekAreaFilter locks axis a frame after peeking starts
        Connections {
            target: edgeSwipeFly.peekLayerObj ? edgeSwipeFly.peekLayerObj.peekFilter : null
            ignoreUnknownSignals: true
            onLeftActiveChanged: {
                if (!edgeSwipeFly.landingCommitted && edgeSwipeFly.rawPeekLive &&
                    edgeSwipeFly.peekLayerObj.peekFilter.leftActive) {
                    edgeSwipeFly.isTopClose = false;
                    edgeSwipeFly.sideDir = 1;
                    harmattanHome.snapToOverview();
                    var r = harmattanHome.overviewCardRect(edgeSwipeFly.activeWinId, "");
                    edgeSwipeFly.dstX = r.x; edgeSwipeFly.dstY = r.y; edgeSwipeFly.dstW = r.w; edgeSwipeFly.dstH = r.h; edgeSwipeFly.dstR = r.radius;
                }
            }
            onRightActiveChanged: {
                if (!edgeSwipeFly.landingCommitted && edgeSwipeFly.rawPeekLive &&
                    edgeSwipeFly.peekLayerObj.peekFilter.rightActive) {
                    edgeSwipeFly.isTopClose = false;
                    edgeSwipeFly.sideDir = -1;
                    harmattanHome.snapToOverview();
                    var r = harmattanHome.overviewCardRect(edgeSwipeFly.activeWinId, "");
                    edgeSwipeFly.dstX = r.x; edgeSwipeFly.dstY = r.y; edgeSwipeFly.dstW = r.w; edgeSwipeFly.dstH = r.h; edgeSwipeFly.dstR = r.radius;
                }
            }
            onTopActiveChanged: {
                if (!edgeSwipeFly.landingCommitted && edgeSwipeFly.rawPeekLive &&
                    edgeSwipeFly.peekLayerObj.peekFilter.topActive) {
                    edgeSwipeFly.isTopClose = true;
                }
            }
            onProgressChanged: {
                if (edgeSwipeFly.rawPeekLive && !edgeSwipeFly.hapticFired &&
                    edgeSwipeFly.peekLayerObj.peekFilter.progress >= 0.96) {
                    edgeSwipeFly.hapticFired = true;
                    haptics.tick();
                }
            }
        }

        Connections {
            target: edgeSwipeFly.appLayerObj ? edgeSwipeFly.appLayerObj.peekFilter : null
            ignoreUnknownSignals: true
            onTopActiveChanged: {
                if (!edgeSwipeFly.landingCommitted && edgeSwipeFly.rawPeekLive &&
                    edgeSwipeFly.appLayerObj.peekFilter.topActive) {
                    edgeSwipeFly.isTopClose = true;
                }
            }
            onProgressChanged: {
                if (edgeSwipeFly.rawTopCloseLive && !edgeSwipeFly.hapticFired &&
                    edgeSwipeFly.appLayerObj.peekFilter.progress >= 0.96) {
                    edgeSwipeFly.hapticFired = true;
                    haptics.tick();
                }
            }
        }

        // Authentic Nokia N9 Two-Phase Edge-Swipe:
        //  Phase 1 (dragging): Full-size app window slides 1:1 with finger (peeling over scaling-up Overview)
        //  Phase 2 (released): OutQuint 250-265ms glide into Overview card slot (or slide straight off bottom on Top-Close!)
        Connections {
            target: edgeSwipeFly.peekLayerObj
            ignoreUnknownSignals: true
            onClosingChanged: {
                if (edgeSwipeFly.peekLayerObj && edgeSwipeFly.peekLayerObj.closing) {
                    edgeSwipeFly.commitLanding(edgeSwipeFly.isTopClose);
                }
            }
        }

        Connections {
            target: edgeSwipeFly.appLayerObj
            ignoreUnknownSignals: true
            onClosingChanged: {
                if (edgeSwipeFly.appLayerObj && edgeSwipeFly.appLayerObj.closing && edgeSwipeFly.rawTopCloseLive) {
                    edgeSwipeFly.commitLanding(true);
                }
            }
        }

        Timer {
            id: topClosedClearTimer
            interval: 480
            repeat: false
            onTriggered: edgeSwipeFly.recentlyTopClosedWinId = 0
        }

        property int recentlyTopClosedWinId: 0

        NumberAnimation {
            id: landAnim
            target: edgeSwipeFly
            property: "landP"
            from: 0.0
            to: 1.0
            duration: 265
            easing.type: Easing.OutQuint
            onStopped: {
                if (edgeSwipeFly.isTopClose && edgeSwipeFly.activeWinId > 0) {
                    edgeSwipeFly.recentlyTopClosedWinId = edgeSwipeFly.activeWinId;
                    topClosedClearTimer.restart();
                }
                if (edgeSwipeFly.peekLayerObj && edgeSwipeFly.peekLayerObj.mefishHoldPeekHidden !== undefined) {
                    edgeSwipeFly.peekLayerObj.mefishHoldPeekHidden = false;
                }
                if (edgeSwipeFly.appLayerObj && edgeSwipeFly.appLayerObj.mefishHoldPeekHidden !== undefined) {
                    edgeSwipeFly.appLayerObj.mefishHoldPeekHidden = false;
                }
                edgeSwipeFly.landingCommitted = false;
                edgeSwipeFly.activeWinId = 0;
                edgeSwipeFly.activeCoverId = 0;
                edgeSwipeFly.isTopClose = false;
                edgeSwipeFly.isBottomSwipe = false;
                edgeSwipeFly.hapticFired = false;
            }
        }

        visible: active

        Rectangle {
            id: flyRect

            // N9 Closeable.qml top-down close: full-width window slides straight off the bottom edge!
            x: {
                if (edgeSwipeFly.isTopClose) return 0;
                if (edgeSwipeFly.landingCommitted) {
                    return edgeSwipeFly.relX + (edgeSwipeFly.dstX - edgeSwipeFly.relX) * edgeSwipeFly.landP;
                }
                // Real Nokia N9 Phase 1: full-size horizontal 1:1 finger peel!
                return edgeSwipeFly.sideDir >= 0 ? edgeSwipeFly.leftPx : -edgeSwipeFly.rightPx;
            }
            y: {
                if (edgeSwipeFly.isTopClose) {
                    return edgeSwipeFly.landingCommitted
                        ? (edgeSwipeFly.relY + (bridge.height - edgeSwipeFly.relY) * edgeSwipeFly.landP)
                        : edgeSwipeFly.topPx;
                }
                return edgeSwipeFly.landingCommitted
                    ? (edgeSwipeFly.relY + (edgeSwipeFly.dstY - edgeSwipeFly.relY) * edgeSwipeFly.landP)
                    : 0;
            }
            width: {
                if (edgeSwipeFly.isTopClose) return bridge.width;
                return edgeSwipeFly.landingCommitted
                    ? (edgeSwipeFly.relW + (edgeSwipeFly.dstW - edgeSwipeFly.relW) * edgeSwipeFly.landP)
                    : bridge.width;
            }
            height: {
                if (edgeSwipeFly.isTopClose) return bridge.height;
                return edgeSwipeFly.landingCommitted
                    ? (edgeSwipeFly.relH + (edgeSwipeFly.dstH - edgeSwipeFly.relH) * edgeSwipeFly.landP)
                    : bridge.height;
            }
            radius: {
                if (edgeSwipeFly.isTopClose) {
                    return edgeSwipeFly.bezelR * Math.min(1.0, edgeSwipeFly.dragP * 2.5);
                }
                if (edgeSwipeFly.landingCommitted) {
                    return edgeSwipeFly.relR + (edgeSwipeFly.dstR - edgeSwipeFly.relR) * edgeSwipeFly.landP;
                }
                return edgeSwipeFly.bezelR * Math.min(1.0, edgeSwipeFly.dragNorm * 3.0);
            }
            opacity: edgeSwipeFly.isTopClose && edgeSwipeFly.landingCommitted
                ? Math.max(0.0, 1.0 - edgeSwipeFly.landP * 0.55)
                : 1.0

            color: "#14161A"
            border.width: (edgeSwipeFly.landingCommitted && !edgeSwipeFly.isTopClose) ? 1 : 0
            border.color: "#22FFFFFF"

            // Authentic Nokia N9 24 N9 px layered gradient drop shadow on peeling edge (dropshadow.png)!
            Row {
                visible: !edgeSwipeFly.isTopClose && !edgeSwipeFly.landingCommitted && edgeSwipeFly.sideDir >= 0 && edgeSwipeFly.leftPx > 2
                x: -width; y: 0; height: parent.height
                Rectangle { width: esTheme.ipx(8); height: parent.height; color: "#0D000000" }
                Rectangle { width: esTheme.ipx(6); height: parent.height; color: "#28000000" }
                Rectangle { width: esTheme.ipx(5); height: parent.height; color: "#54000000" }
                Rectangle { width: esTheme.ipx(5); height: parent.height; color: "#92000000" }
            }
            Row {
                visible: !edgeSwipeFly.isTopClose && !edgeSwipeFly.landingCommitted && edgeSwipeFly.sideDir < 0 && edgeSwipeFly.rightPx > 2
                x: parent.width; y: 0; height: parent.height
                Rectangle { width: esTheme.ipx(5); height: parent.height; color: "#92000000" }
                Rectangle { width: esTheme.ipx(5); height: parent.height; color: "#54000000" }
                Rectangle { width: esTheme.ipx(6); height: parent.height; color: "#28000000" }
                Rectangle { width: esTheme.ipx(8); height: parent.height; color: "#0D000000" }
            }
            Column {
                visible: edgeSwipeFly.isTopClose && (edgeSwipeFly.topPx > 2 || edgeSwipeFly.landingCommitted)
                x: 0; y: -height; width: parent.width
                Rectangle { width: parent.width; height: esTheme.ipx(8); color: "#0D000000" }
                Rectangle { width: parent.width; height: esTheme.ipx(6); color: "#28000000" }
                Rectangle { width: parent.width; height: esTheme.ipx(5); color: "#54000000" }
                Rectangle { width: parent.width; height: esTheme.ipx(5); color: "#92000000" }
            }

            // Authentic N9 max-swipe-close-dim-factor subtle darken over window while pulling down to close!
            Rectangle {
                visible: edgeSwipeFly.isTopClose
                anchors.fill: parent
                radius: parent.radius
                color: "#000000"
                opacity: 0.28 * (edgeSwipeFly.landingCommitted ? 1.0 : edgeSwipeFly.dragP)
                z: 15
            }

            // Final-phase card header & Sailfish Cover cross-morph so landing onto Overview slot is 100% seamless!
            readonly property real cardMorphAlpha: (!edgeSwipeFly.isTopClose && edgeSwipeFly.landingCommitted)
                ? Math.max(0.0, Math.min(1.0, (edgeSwipeFly.landP - 0.42) / 0.58))
                : 0.0
            readonly property real hdrOffset: (MeFishConfig.overviewHeaders && !edgeSwipeFly.isTopClose)
                ? Math.round(esTheme.ipx(32) * cardMorphAlpha) : 0
            readonly property Item wItemObj: edgeSwipeFly.activeWinId > 0
                ? Lipstick.compositor.windowForId(edgeSwipeFly.activeWinId) : null
            readonly property bool prefersCoverOnLand: !edgeSwipeFly.isTopClose
                && edgeSwipeFly.activeCoverId > 0
                && esCoverPix.hasPixmap
                && (MeFishConfig.overviewMode === "cover" ||
                    !(wItemObj && wItemObj.surface && wItemObj.surface.visibility !== QtWin.Window.Hidden))

            WindowPixmapItem {
                id: esMainPix
                x: 0
                y: flyRect.hdrOffset
                width: parent.width
                height: Math.max(1, parent.height - flyRect.hdrOffset)
                windowId: edgeSwipeFly.activeWinId
                radius: flyRect.radius
                smooth: true
                opacity: flyRect.prefersCoverOnLand ? (1.0 - flyRect.cardMorphAlpha) : 1.0

                readonly property real aspectC: (width > 0 && height > 0) ? (width / height) : 0.45
                readonly property real aspectW: (windowSize.width > 0 && windowSize.height > 0)
                    ? (windowSize.width / windowSize.height) : 0.45
                readonly property real rxScale: (windowSize.width > 0 && windowSize.height > 0)
                    ? Math.min(1.0, aspectC / aspectW) : 1.0
                readonly property real ryScale: (windowSize.width > 0 && windowSize.height > 0)
                    ? Math.min(1.0, aspectW / aspectC) : 1.0
                readonly property real rTopSkip: (windowSize.height > 0 && !edgeSwipeFly.isTopClose)
                    ? Math.min(0.045, (harmattanHome.statusBarH / windowSize.height) * 0.65) * edgeSwipeFly.visualProgress
                    : 0.0

                xScale: rxScale
                yScale: ryScale
                xOffset: (1.0 - rxScale) * 0.5
                yOffset: Math.max(0.0, Math.min(1.0 - ryScale, rTopSkip))
            }

            WindowPixmapItem {
                id: esCoverPix
                x: 0
                y: flyRect.hdrOffset
                width: parent.width
                height: Math.max(1, parent.height - flyRect.hdrOffset)
                windowId: (!edgeSwipeFly.isTopClose && edgeSwipeFly.activeCoverId > 0) ? edgeSwipeFly.activeCoverId : 0
                radius: flyRect.radius
                smooth: true
                visible: flyRect.prefersCoverOnLand && flyRect.cardMorphAlpha > 0.01
                opacity: flyRect.cardMorphAlpha
                xScale: (windowSize.width > 0 && windowSize.height > 0 && width > 0 && height > 0)
                    ? Math.min(1.0, (windowSize.height / windowSize.width) / (height / width)) : 1.0
                yScale: (windowSize.width > 0 && windowSize.height > 0 && width > 0 && height > 0)
                    ? Math.min(1.0, (windowSize.width / windowSize.height) / (width / height)) : 1.0
            }

            // Overview Card top title strip fading in smoothly as card lands!
            Rectangle {
                visible: MeFishConfig.overviewHeaders && !edgeSwipeFly.isTopClose && flyRect.cardMorphAlpha > 0.01
                opacity: flyRect.cardMorphAlpha
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: esTheme.ipx(32)
                radius: flyRect.radius
                color: "#F0111419"

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: parent.radius
                    color: parent.color
                }

                Image {
                    id: esHdrIcn
                    width: esTheme.ipx(20)
                    height: width
                    x: esTheme.ipx(8)
                    anchors.verticalCenter: parent.verticalCenter
                    source: edgeSwipeFly.activeIcon
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                Text {
                    anchors.left: esHdrIcn.right
                    anchors.leftMargin: esTheme.ipx(6)
                    anchors.right: parent.right
                    anchors.rightMargin: esTheme.ipx(8)
                    anchors.verticalCenter: parent.verticalCenter
                    text: edgeSwipeFly.activeLabel
                    color: "#FFFFFF"
                    font.family: esTheme.fontBold
                    font.bold: true
                    font.pixelSize: esTheme.tpx(14.5, true)
                    elide: Text.ElideRight
                }
            }
        }
    }

    // =========================================================================
    // 2. COMPOSITOR-LEVEL HARMATTAN SPATIAL TRANSITION STAGE (Icon / Card / Deck / Center)
    // Reparented onto layersParent (above HomeLayer & AppLayer) for zero-flicker handoff!
    // =========================================================================
    HarmattanTransitionStage {
        id: transitionStage
        width: bridge.width
        height: bridge.height
        appLayerObj: Lipstick.compositor ? Lipstick.compositor.appLayer : null
        statusBarInset: harmattanHome.statusBarH
    }

    // =========================================================================
    // 3. COMPOSITOR-LEVEL NOKIA N9 BOTTOM-EDGE LIFT & QUICK LAUNCH OVERLAY
    // Reparented onto layersParent (z: 45) — zero LauncherLayer conflicts!
    // =========================================================================
    HarmattanQuickLaunch {
        id: quickLaunchOverlay
        width: bridge.width
        height: bridge.height
        bridgeObj: bridge
        appLayerObj: Lipstick.compositor ? Lipstick.compositor.appLayer : null
        lockLayerObj: Lipstick.compositor ? Lipstick.compositor.lockScreenLayer : null
        topMenuLayerObj: Lipstick.compositor ? Lipstick.compositor.topMenuLayer : null
        dockEnabled: MeFishSystem.shellDock
        swipeEnabled: !!shellSwipeCfg.value
    }

    Binding {
        target: Lipstick.compositor ? Lipstick.compositor.appLayer : null
        property: "mefishSuppressed"
        value: (!!shellSwipeCfg.value && transitionStage.suppressAppLayer) || quickLaunchOverlay.suppressAppLayer
        when: !!(Lipstick.compositor && Lipstick.compositor.appLayer && Lipstick.compositor.appLayer.mefishSuppressed !== undefined)
    }

    // Authentic Nokia N9: full-width top edge in foreground apps closes the app (since Status Menu opens on single-tap, NOT pull-down!)
    Binding {
        target: (Lipstick.compositor && Lipstick.compositor.appLayer) ? Lipstick.compositor.appLayer.peekFilter : null
        property: "topAcceptMargin"
        value: bridge.width > 0 ? bridge.width : 1080
        when: !!(shellSwipeCfg.value && MeFishSystem.shellTopMenu && Lipstick.compositor && Lipstick.compositor.appLayer)
    }

    // Authentic Nokia N9: single-tapping the top status bar area opens Status Indicator Menu even inside foreground apps!
    Binding {
        target: MeFishSystem
        property: "watchTopBarTap"
        value: MeFishSystem.shellTopMenu
    }

    Connections {
        target: MeFishSystem
        onTopBarTapped: {
            if (!MeFishSystem.shellTopMenu || !Lipstick.compositor || !Lipstick.compositor.topMenuLayer) return;
            if (Lipstick.compositor.homeActive && !MeFishConfig.systemStatusBar) return; // Handled directly by Home's own StatusBar with 0.6 press-dim & haptics
            if (Lipstick.compositor.topMenuLayer.exposed) return; // Handled directly by HarmattanTopMenu's docked StatusBar
            if (Lipstick.compositor.lockScreenLayer && Lipstick.compositor.lockScreenLayer.locked) return;
            if ((Lipstick.compositor.appLayer && Lipstick.compositor.appLayer.active) || Lipstick.compositor.homeActive) {
                if (quickLaunchOverlay.latched) quickLaunchOverlay.dismissDock(true);
                haptics.tick();
                Lipstick.compositor.powerKeyPressed = false;
                Lipstick.compositor.topMenuLayer.show();
            }
        }
    }

    // Prevent Sailfish's full-screen topMenuInteractiveArea from stealing mid-screen pull-down-to-Search on Harmattan Home!
    Binding {
        target: (Lipstick.compositor && Lipstick.compositor.topMenuLayer && Lipstick.compositor.topMenuLayer.interactiveArea)
            ? Lipstick.compositor.topMenuLayer.interactiveArea : null
        property: "enabled"
        value: false
        when: !!(Lipstick.compositor && Lipstick.compositor.topMenuLayer &&
                 Lipstick.compositor.topMenuLayer.interactiveArea &&
                 (MeFishSystem.shellTopMenu || (!Lipstick.compositor.topMenuLayer.exposed && MeFishConfig.pullDown !== "quick_settings")))
    }

    Connections {
        target: Lipstick.compositor ? Lipstick.compositor.appLayer : null
        ignoreUnknownSignals: true
        onMefishWindowActivated: {
            if (!shellSwipeCfg.value || newWinId <= 0) return;
            transitionStage.notifyAppLayerWindow(prevWinId, newWinId, bridge.metaForWindowId(newWinId));
        }
    }

    Component.onDestruction: {
        MeFishSystem.watchTopBarTap = false;
        quickLaunchOverlay.cleanupImmediate();
        if (Lipstick.compositor && Lipstick.compositor.appLayer) {
            if (Lipstick.compositor.appLayer.mefishSuppressed !== undefined) {
                Lipstick.compositor.appLayer.mefishSuppressed = false;
            }
            if (Lipstick.compositor.appLayer.mefishHoldPeekHidden !== undefined) {
                Lipstick.compositor.appLayer.mefishHoldPeekHidden = false;
            }
        }
        if (Lipstick.compositor && Lipstick.compositor.peekingLayer &&
            Lipstick.compositor.peekingLayer.mefishHoldPeekHidden !== undefined) {
            Lipstick.compositor.peekingLayer.mefishHoldPeekHidden = false;
        }
        quickLaunchOverlay.parent = null;
        transitionStage.parent = null;
    }

    Timer {
        interval: 30000
        repeat: true
        running: Lipstick.compositor.homeActive
        onTriggered: bridge.rebuildPim()
    }

    function ensureHomeWindowFocus() {
        if (!Lipstick.compositor || !Lipstick.compositor.homeLayer) return;
        var hl = Lipstick.compositor.homeLayer;
        var ll = Lipstick.compositor.lockScreenLayer;
        var al = Lipstick.compositor.appLayer;
        if (!Lipstick.compositor.deviceIsLocked &&
            !(ll && (ll.locked || ll.active)) &&
            !(al && al.window && al.active) &&
            hl.window &&
            Lipstick.compositor.topmostWindow === null) {
            Lipstick.compositor.setCurrentWindow(hl.window);
        }
    }

    Timer {
        id: bootFocusGuardTimer
        interval: 80
        repeat: false
        onTriggered: bridge.ensureHomeWindowFocus()
    }

    Connections {
        target: Lipstick.compositor ? Lipstick.compositor.homeLayer : null
        ignoreUnknownSignals: true
        onWindowChanged: bootFocusGuardTimer.restart()
    }

    Connections {
        target: Lipstick.compositor ? Lipstick.compositor.lockScreenLayer : null
        ignoreUnknownSignals: true
        onLockedChanged: bootFocusGuardTimer.restart()
    }

    Component.onCompleted: {
        if (Lipstick.compositor && Lipstick.compositor.peekingLayer && Lipstick.compositor.peekingLayer.parent) {
            transitionStage.parent = Lipstick.compositor.peekingLayer.parent;
            transitionStage.anchors.fill = transitionStage.parent;
            transitionStage.z = 2;

            quickLaunchOverlay.parent = Lipstick.compositor.peekingLayer.parent;
            quickLaunchOverlay.anchors.fill = quickLaunchOverlay.parent;
            quickLaunchOverlay.z = 45;
        }
        bootFocusGuardTimer.restart();
        try {
            _silicaScreenProbe = Qt.createQmlObject(
                'import QtQuick 2.6; import Sailfish.Silica 1.0; Item {' +
                '  visible: false;' +
                '  readonly property rect topCutout: Screen.topCutout;' +
                '  readonly property real topCornerR: Math.max(Screen.topLeftCorner ? Screen.topLeftCorner.radius : 0, Screen.topRightCorner ? Screen.topRightCorner.radius : 0);' +
                '  readonly property real bottomCornerR: Math.max(Screen.bottomLeftCorner ? Screen.bottomLeftCorner.radius : 0, Screen.bottomRightCorner ? Screen.bottomRightCorner.radius : 0);' +
                '  onTopCutoutChanged: if (parent && parent.syncDisplayCutoutMetrics) parent.syncDisplayCutoutMetrics();' +
                '  onTopCornerRChanged: if (parent && parent.syncDisplayCutoutMetrics) parent.syncDisplayCutoutMetrics();' +
                '  onBottomCornerRChanged: if (parent && parent.syncDisplayCutoutMetrics) parent.syncDisplayCutoutMetrics();' +
                '}',
                bridge, "lipSilicaScreenProbe");
            bridge.syncDisplayCutoutMetrics();
        } catch (e) { _silicaScreenProbe = null; }

        try {
            _locStatus = Qt.createQmlObject(
                'import QtQuick 2.6; import com.jolla.lipstick 0.1; LocationStatus {}',
                bridge, "lipLocStatus");
        } catch (e) { _locStatus = null; }

        try {
            _callState = Qt.createQmlObject(
                'import QtQuick 2.6; import Nemo.Mce 1.0; MceCallState {}',
                bridge, "lipCallState");
        } catch (e) { _callState = null; }

        try {
            _alarmsModel = Qt.createQmlObject(
                'import QtQuick 2.6; import Nemo.Alarms 1.0; AlarmsModel {}',
                bridge, "lipAlarmsModel");
            if (_alarmsModel && _alarmsModel.countChanged) {
                _alarmsModel.countChanged.connect(bridge.rebuildPim);
            }
        } catch (e) { _alarmsModel = null; }

        try {
            _calModel = Qt.createQmlObject(
                'import QtQuick 2.6; import org.nemomobile.calendar.lightweight 1.0; CalendarEventsModel { startDate: new Date(); eventLimit: 4 }',
                bridge, "lipCalModel");
            if (_calModel && _calModel.countChanged) {
                _calModel.countChanged.connect(function() {
                    var evs = [];
                    for (var i = 0; i < _calModel.count && i < 4; ++i) {
                        var item = _calModel.get ? _calModel.get(i) : null;
                        if (item) {
                            var st = item.startTime ? Qt.formatTime(item.startTime, "HH:mm") : "";
                            evs.push({
                                title: item.displayLabel || "",
                                timeText: st,
                                allDay: !!item.allDay,
                                color: item.color || "#4591FF"
                            });
                        }
                    }
                    bridge.syncedAgenda = evs;
                });
            }
        } catch (e) { _calModel = null; }

        bridge.syncLocalizedLauncherTitles();
        winSyncDebounce.restart();
        notifSyncDebounce.restart();
        bridge.rebuildPim();
    }
}
