import QtQuick 2.6
import org.nemomobile.lipstick 0.1
import com.jolla.lipstick 0.1
import Sailfish.Lipstick 1.0
import Nemo.Configuration 1.0
import MeFish 1.0
import "../qml/components"
import "../qml/components/N9Strings.js" as S

// 1:1 Video-Verified Nokia N9 MeeGo 1.2 Harmattan PR1.3 Lock Screen & LPM Standby Glance (vid_n9_e_real_lockscreen.mp4)!
//  - Transparent top Lock Screen StatusBar WITHOUT duplicate small right-hand clock
//  - UPPER-RIGHT right-aligned huge Nokia Pure Light Clock (88 N9 px) + Date ("2026年12月29日星期二") in both LPM & Lock Screen!
//  - LOWER-LEFT Blanco Event notifications & MPRIS Music row
//  - Rich Harmattan cyan/blue organic feather-wave default Lock Screen backdrop (when no custom photo is set),
//    revealing live HarmattanHome directly underneath as lockSheet is dragged in any direction!
//  - Upward-peek 4-Icon Quick Launch Bar (Phone | Messages | Camera | Browser) on pure #000000.
Item {
    id: lockRoot

    property Item hostLockItem: null
    property Item hostLockScreen: null

    anchors.fill: parent

    N9Theme {
        id: lkTheme
        screenWidth: lockRoot.width > 0 ? lockRoot.width : 1080
        screenHeight: lockRoot.height > 0 ? lockRoot.height : 2400
    }
    readonly property alias theme: lkTheme
    N9Haptics { id: haptics }

    ConfigurationValue {
        id: lkDockCfg
        key: "/desktop/mefish/shell_dock"
        defaultValue: true
    }

    function u(v) { return lkTheme.px(v) }
    function iu(v) { return lkTheme.ipx(v) }
    function tu(v) { return lkTheme.tpx(v, false) }

    readonly property bool isLpm: !!(hostLockScreen && hostLockScreen.lowPowerMode)
    readonly property bool dockAllowed: !isLpm && !!lkDockCfg.value
    readonly property real dockH: iu(108)
    property var nowDate: new Date()
    property string clockStr: formatClock(nowDate)
    property real dragDX: 0
    property real dragDY: 0
    property real bounceOffsetX: 0
    property bool quickLaunchOpen: false
    property bool hapticCrossed: false
    property bool suppressSlideAnim: false
    property bool unlockedHidden: false
    property bool notifDragging: false
    property var pendingNotifObj: null

    function resetSheetImmediate() {
        tapBounceAnim.stop();
        suppressSlideAnim = true;
        quickLaunchOpen = false;
        dragDX = 0;
        dragDY = 0;
        bounceOffsetX = 0;
        pendingNotifObj = null;
        suppressSlideAnim = false;
    }

    // Authentic Nokia N9 Motion Guide 2.1 tap-to-bounce edge hint (libsysuid-screenlock-nokia.css):
    // Tapping lock screen nudges sheet 30 N9 px toward center (150ms OutExpo) then settles back (600ms InOutQuart)!
    SequentialAnimation {
        id: tapBounceAnim
        property real targetX: 0
        NumberAnimation {
            target: lockRoot
            property: "bounceOffsetX"
            to: tapBounceAnim.targetX
            duration: 150
            easing.type: Easing.OutExpo
        }
        NumberAnimation {
            target: lockRoot
            property: "bounceOffsetX"
            to: 0
            duration: 600
            easing.type: Easing.InOutQuart
        }
    }

    function triggerTapBounce(tapX) {
        if (isLpm || unlockedHidden || quickLaunchOpen) return;
        tapBounceAnim.stop();
        var delta = u(30);
        tapBounceAnim.targetX = (tapX < lockRoot.width * 0.5) ? delta : -delta;
        haptics.tick();
        tapBounceAnim.start();
    }

    // Authentic Nokia N9 Quick Launch order: Phone, Messages, Camera, Web Browser
    readonly property var dockApps: [
        { art: "n9_app_telephony", desktop: "voicecall-ui.desktop", fallback: "jolla-contacts.desktop", labelKey: "ql_phone", tint: "#48A622" },
        { art: "n9_app_conversation", desktop: "jolla-messages.desktop", fallback: "", labelKey: "ql_messages", tint: "#166CE0" },
        { art: "n9_app_camera", desktop: "jolla-camera.desktop", fallback: "", labelKey: "ql_camera", tint: "#6B7078" },
        { art: "n9_app_browser", desktop: "sailfish-browser.desktop", fallback: "", labelKey: "ql_browser", tint: "#1A79C7" }
    ]

    function formatClock(d) {
        var h = d.getHours();
        var m = d.getMinutes();
        return (h < 10 ? "0" : "") + h + ":" + (m < 10 ? "0" : "") + m;
    }

    function formatN9LockDate(d, isZh) {
        if (!d) d = new Date();
        if (isZh) {
            return d.getFullYear() + "年" + (d.getMonth() + 1) + "月" + d.getDate() + "日" + S.formatDateDay(d, true);
        }
        return S.formatDateDay(d, false) + ", " + S.formatDateFull(d, false);
    }

    function blancoEventIcon(nObj) {
        if (!nObj) return lkTheme.art("n9_info");
        var low = ((nObj.appIcon || "") + " " + (nObj.appName || "") + " " + (nObj.category || "")).toLowerCase();
        if (low.indexOf("messag") >= 0 || low.indexOf("sms") >= 0) return lkTheme.art("n9_content_sms");
        if (low.indexOf("chat") >= 0 || low.indexOf("im") >= 0 || low.indexOf("qq") >= 0 || low.indexOf("wechat") >= 0) return lkTheme.art("n9_content_chat");
        if (low.indexOf("mail") >= 0 || low.indexOf("email") >= 0) return lkTheme.art("n9_content_email");
        if (low.indexOf("call") >= 0 || low.indexOf("phone") >= 0 || low.indexOf("voice") >= 0) return lkTheme.art("n9_content_call");
        if (low.indexOf("calendar") >= 0 || low.indexOf("alarm") >= 0) return lkTheme.art("n9_content_calendar");
        if (nObj.appIcon && nObj.appIcon.length > 0) {
            if (nObj.appIcon.indexOf("/") === 0) return "file://" + nObj.appIcon;
            if (nObj.appIcon.indexOf("image://") === 0 || nObj.appIcon.indexOf("file://") === 0) return nObj.appIcon;
            return "image://theme/" + nObj.appIcon;
        }
        return lkTheme.art("n9_info");
    }

    function launchFromLockDock(slot, idx) {
        haptics.tick();
        var slotW = lkDockRow.width / 4;
        var iconSz = iu(72);
        var gx = iu(14) + (idx || 0) * slotW + (slotW - iconSz) * 0.5;
        var gy = lockRoot.height - lockRoot.dockH + (lockRoot.dockH - iconSz) * 0.5;
        var icnSrc = MeFishConfig.iconStyle === "n9"
            ? lkTheme.art(slot.art)
            : ("image://mefish-icon/app/" + slot.desktop + "/" + MeFishConfig.iconStyle + "/" + MeFishConfig.iconShape);
        var lbl = S.t(MeFishConfig.isZh, slot.labelKey);

        quickLaunchOpen = false;
        dragDX = 0;
        dragDY = 0;
        unlockedHidden = true;
        Lipstick.compositor.unlock();
        var br = Desktop.instance ? Desktop.instance.mefishBridge : null;
        if (br && br.launchFromExternalRect) {
            br.launchFromExternalRect(slot.desktop, slot.fallback, gx, gy, iconSz, iconSz, lbl, icnSrc, slot.tint);
            return;
        }
        MeFishApps.launchApp(slot.desktop);
    }

    Timer {
        interval: 10000
        repeat: true
        running: lockRoot.visible
        onTriggered: {
            lockRoot.nowDate = new Date();
            lockRoot.clockStr = lockRoot.formatClock(lockRoot.nowDate);
        }
    }

    onVisibleChanged: {
        if (visible && (!Lipstick.compositor || !Lipstick.compositor.lockScreenLayer || Lipstick.compositor.lockScreenLayer.locked)) {
            unlockedHidden = false;
            resetSheetImmediate();
            nowDate = new Date();
            clockStr = formatClock(nowDate);
        }
    }

    Connections {
        target: Lipstick.compositor ? Lipstick.compositor.lockScreenLayer : null
        ignoreUnknownSignals: true
        onLockedChanged: {
            if (Lipstick.compositor.lockScreenLayer.locked) {
                unlockDispatch.stop();
                lockRoot.unlockedHidden = false;
                lockRoot.resetSheetImmediate();
                lockRoot.nowDate = new Date();
                lockRoot.clockStr = lockRoot.formatClock(lockRoot.nowDate);
            }
        }
    }

    JollaNotificationListModel {
        id: lockNotifs
    }

    property QtObject _mpris: null
    property QtObject _callState: null
    Component.onCompleted: {
        try {
            _mpris = Qt.createQmlObject(
                'import QtQuick 2.6; import Amber.Mpris 1.0; MprisController {}',
                lockRoot, "lkMpris");
        } catch (e) { _mpris = null; }
        try {
            _callState = Qt.createQmlObject(
                'import QtQuick 2.6; import Nemo.Mce 1.0; MceCallState {}',
                lockRoot, "lkCallState");
        } catch (e) { _callState = null; }
    }

    // Subtle dark scrim behind sliding lock card so live HarmattanHome underneath emerges with 3D depth!
    readonly property real slideDistNorm: Math.min(1.0, Math.sqrt(dragDX * dragDX + dragDY * dragDY) / Math.max(1, width * 0.85))
    Rectangle {
        visible: !lockRoot.unlockedHidden
        anchors.fill: parent
        color: "#000000"
        opacity: lockRoot.isLpm ? 1.0 : (0.38 * (1.0 - lockRoot.slideDistNorm))
    }

    // =========================================================================
    // UNDERLAY: NOKIA N9 LOCK SCREEN 4-ICON QUICK LAUNCH BAR (pure #000000)
    // =========================================================================
    Rectangle {
        id: lockQuickLaunch
        visible: !lockRoot.unlockedHidden && lockRoot.dockAllowed && (lockRoot.dragDY < -2 || lockRoot.quickLaunchOpen)
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: lockRoot.dockH
        color: "#000000"
        z: 1

        Row {
            id: lkDockRow
            anchors.fill: parent
            anchors.leftMargin: Math.max(lockRoot.iu(14), Math.round(MeFishConfig.bottomCornerRadius * 0.32))
            anchors.rightMargin: Math.max(lockRoot.iu(14), Math.round(MeFishConfig.bottomCornerRadius * 0.32))
            anchors.bottomMargin: Math.round(MeFishConfig.bottomCornerRadius * 0.16)

            Repeater {
                model: lockRoot.dockApps.length
                delegate: Item {
                    readonly property var slot: lockRoot.dockApps[index]
                    width: lkDockRow.width / 4
                    height: lkDockRow.height

                    Image {
                        width: lockRoot.iu(74)
                        height: width
                        anchors.centerIn: parent
                        source: MeFishConfig.iconStyle === "n9"
                            ? lkTheme.art(slot.art)
                            : ("image://mefish-icon/app/" + slot.desktop + "/" + MeFishConfig.iconStyle + "/" + MeFishConfig.iconShape)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        opacity: lkSlotMa.pressed ? 0.55 : 1.0
                        scale: lkSlotMa.pressed ? 0.95 : 1.0
                        Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                    }

                    MouseArea {
                        id: lkSlotMa
                        anchors.fill: parent
                        onClicked: lockRoot.launchFromLockDock(slot, index)
                    }
                }
            }
        }
    }

    // =========================================================================
    // FOREGROUND SLIDING HARMATTAN LOCK SHEET (4-Way OutQuint Peel + N9 Tap Bounce + Rounded Corners + 24px Drop Shadow)
    // =========================================================================
    Item {
        id: lockSheet
        visible: !lockRoot.unlockedHidden
        width: parent.width
        height: parent.height
        x: lockRoot.dragDX + lockRoot.bounceOffsetX
        y: lockRoot.dragDY
        z: 2

        Behavior on x { enabled: !unlockMa.pressed && !lockRoot.notifDragging && !lockRoot.suppressSlideAnim && !tapBounceAnim.running; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
        Behavior on y { enabled: !unlockMa.pressed && !lockRoot.suppressSlideAnim; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

        // Authentic Nokia N9 24 N9 px directional drop shadows on all 4 peeling edges (dropshadow.png)
        Row {
            visible: lockSheet.x > 2
            x: -width; y: 0; height: parent.height
            Rectangle { width: lockRoot.iu(8); height: parent.height; color: "#0D000000" }
            Rectangle { width: lockRoot.iu(6); height: parent.height; color: "#28000000" }
            Rectangle { width: lockRoot.iu(5); height: parent.height; color: "#54000000" }
            Rectangle { width: lockRoot.iu(5); height: parent.height; color: "#92000000" }
        }
        Row {
            visible: lockSheet.x < -2
            x: parent.width; y: 0; height: parent.height
            Rectangle { width: lockRoot.iu(5); height: parent.height; color: "#92000000" }
            Rectangle { width: lockRoot.iu(5); height: parent.height; color: "#54000000" }
            Rectangle { width: lockRoot.iu(6); height: parent.height; color: "#28000000" }
            Rectangle { width: lockRoot.iu(8); height: parent.height; color: "#0D000000" }
        }
        Column {
            visible: lockSheet.y > 2
            x: 0; y: -height; width: parent.width
            Rectangle { width: parent.width; height: lockRoot.iu(8); color: "#0D000000" }
            Rectangle { width: parent.width; height: lockRoot.iu(6); color: "#28000000" }
            Rectangle { width: parent.width; height: lockRoot.iu(5); color: "#54000000" }
            Rectangle { width: parent.width; height: lockRoot.iu(5); color: "#92000000" }
        }
        Column {
            visible: lockSheet.y < -2
            x: 0; y: parent.height; width: parent.width
            Rectangle { width: parent.width; height: lockRoot.iu(5); color: "#92000000" }
            Rectangle { width: parent.width; height: lockRoot.iu(5); color: "#54000000" }
            Rectangle { width: parent.width; height: lockRoot.iu(6); color: "#28000000" }
            Rectangle { width: parent.width; height: lockRoot.iu(8); color: "#0D000000" }
        }

        // Clipped lock sheet interior with subtle Harmattan rounded corners when lifted off screen edges
        Rectangle {
            id: lockClipBody
            anchors.fill: parent
            clip: true
            color: "#000000"
            radius: (Math.abs(lockSheet.x) > 2 || Math.abs(lockSheet.y) > 2) ? lockRoot.u(10) : 0

        // Default Nokia N9 Harmattan signature deep cyan/teal feather-wave backdrop (or pure #000000 in LPM Glance!)
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0;  color: lockRoot.isLpm ? "#000000" : "#071E2E" }
                GradientStop { position: 0.38; color: lockRoot.isLpm ? "#000000" : "#0D4A6B" }
                GradientStop { position: 0.72; color: lockRoot.isLpm ? "#000000" : "#09364F" }
                GradientStop { position: 1.0;  color: lockRoot.isLpm ? "#000000" : "#04131E" }
            }
        }

        // Layered diagonal Harmattan cyan/azure organic feather-ribbons when no custom user wallpaper is set
        Item {
            visible: !lockRoot.isLpm && !MeFishConfig.hasWallpaper
            anchors.fill: parent

            Rectangle {
                width: parent.width * 1.55
                height: parent.height * 0.38
                x: -parent.width * 0.28
                y: parent.height * 0.22
                rotation: -28
                radius: height * 0.5
                opacity: 0.42
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#001488B8" }
                    GradientStop { position: 0.5; color: "#FF1E8FC2" }
                    GradientStop { position: 1.0; color: "#000B3D59" }
                }
            }

            Rectangle {
                width: parent.width * 1.6
                height: parent.height * 0.34
                x: -parent.width * 0.22
                y: parent.height * 0.46
                rotation: -24
                radius: height * 0.5
                opacity: 0.36
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#000E5B85" }
                    GradientStop { position: 0.5; color: "#FF2AA8D8" }
                    GradientStop { position: 1.0; color: "#0007293D" }
                }
            }
        }

        Image {
            visible: !lockRoot.isLpm && MeFishConfig.hasWallpaper
            anchors.fill: parent
            source: MeFishConfig.hasWallpaper ? ("file://" + MeFishConfig.wallpaperPath + "?t=" + MeFishConfig.wallpaperStamp) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
        }

        // Subtle top & bottom legibility vignette over Lock Screen wallpaper
        Rectangle {
            visible: !lockRoot.isLpm
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0;  color: "#4D000000" }
                GradientStop { position: 0.30; color: "#14000000" }
                GradientStop { position: 0.72; color: "#1A000000" }
                GradientStop { position: 1.0;  color: "#80000000" }
            }
        }

        // Transparent Lock Screen StatusBar WITHOUT duplicate small right-hand clock (vid_n9_e @ 00:01.000!)
        StatusBar {
            id: lockStatusBar
            visible: !lockRoot.isLpm
            theme: lkTheme
            active: lockRoot.visible
            transparentBg: true
            showClock: false
            ongoingCall: lockRoot._callState ? (lockRoot._callState.state === "active") : false
            notifier: lockNotifs.itemCount > 0
            z: 20
            onOpenQuickSettings: {
                Lipstick.compositor.powerKeyPressed = false;
                Lipstick.compositor.topMenuLayer.show();
            }
            onReturnToCall: Lipstick.compositor.unlock()
        }

        // LPM Low-Power Standby top-right battery indicator (vid_n9_e @ 00:00.467!)
        Image {
            readonly property bool rightHole: MeFishConfig.cutoutW > 0 && (MeFishConfig.cutoutX + MeFishConfig.cutoutW * 0.5) > lockRoot.width * 0.70
            visible: lockRoot.isLpm
            anchors.right: parent.right
            anchors.rightMargin: rightHole
                ? Math.max(lockRoot.iu(24), lockRoot.width - MeFishConfig.cutoutX + lockRoot.iu(10))
                : Math.max(lockRoot.iu(24), Math.round(MeFishConfig.cornerRadius * 0.52))
            y: Math.max(MeFishConfig.cutoutSafeTop > 0 ? (MeFishConfig.cutoutY + Math.max(0, (MeFishConfig.cutoutH - height) * 0.5)) : 0,
                        lockRoot.iu(18),
                        Math.round(MeFishConfig.cornerRadius * 0.25))
            height: lockRoot.iu(16)
            fillMode: Image.PreserveAspectFit
            source: "image://mefish-icon/status/n9_status_battery8/0"
            smooth: true
            z: 10
        }

        // =====================================================================
        // UPPER-RIGHT NOKIA N9 LOCK CLOCK & DATE (vid_n9_e @ 00:00.467 & 00:01.000!)
        // Identical coordinates in LPM Standby Glance and Full Lock Screen!
        // =====================================================================
        Column {
            anchors.right: parent.right
            anchors.rightMargin: lockRoot.iu(22)
            y: lockStatusBar.height + lockRoot.iu(4)
            spacing: -lockRoot.iu(4)
            z: 10

            Text {
                anchors.right: parent.right
                text: lockRoot.clockStr
                color: "#FFFFFF"
                font.family: lkTheme.fontLight
                font.pixelSize: lockRoot.iu(88)
                style: lockRoot.isLpm ? Text.Normal : Text.Sunken
                styleColor: "#40000000"
            }

            Row {
                visible: !lockRoot.isLpm
                anchors.right: parent.right
                spacing: lockRoot.iu(10)

                Text {
                    visible: MeFishWeather.hasData
                    text: MeFishWeather.temperature + "\u00B0"
                    color: "#FFFFFF"
                    font.family: lkTheme.fontBold
                    font.bold: true
                    font.pixelSize: lockRoot.tu(21)
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: lockRoot.formatN9LockDate(lockRoot.nowDate, MeFishConfig.isZh)
                    color: "#F2F4F7"
                    font.family: lkTheme.fontRegular
                    font.pixelSize: lockRoot.tu(21)
                    anchors.verticalCenter: parent.verticalCenter
                    style: Text.Sunken
                    styleColor: "#55000000"
                }
            }
        }

        // Whole-screen 1:1 4-Direction Drag/Flick-to-Unlock + Upward Quick Launch Peek + Tap-to-Bounce Hint
        MouseArea {
            id: unlockMa
            anchors.fill: parent
            preventStealing: true
            z: 5
            property real startX: 0
            property real startY: 0
            property real lastX: 0
            property real lastY: 0
            property double lastMs: 0
            property real velX: 0
            property real velY: 0
            property real baseDY: 0
            property int axisLock: 0 // 0=free, 1=horizontal, 2=vertical

            onPressed: {
                tapBounceAnim.stop();
                lockRoot.bounceOffsetX = 0;
                var gp = mapToItem(lockRoot, mouse.x, mouse.y);
                startX = gp.x;
                startY = gp.y;
                lastX = gp.x;
                lastY = gp.y;
                lastMs = Date.now();
                velX = 0;
                velY = 0;
                axisLock = 0;
                baseDY = lockRoot.quickLaunchOpen ? -lockRoot.dockH : 0;
                lockRoot.hapticCrossed = false;
            }
            onPositionChanged: {
                if (lockRoot.isLpm) return;
                var gp = mapToItem(lockRoot, mouse.x, mouse.y);
                var now = Date.now();
                var dt = Math.max(1, now - lastMs);
                velX = 0.6 * velX + 0.4 * ((gp.x - lastX) / dt);
                velY = 0.6 * velY + 0.4 * ((gp.y - lastY) / dt);
                lastX = gp.x;
                lastY = gp.y;
                lastMs = now;

                var dx = gp.x - startX;
                var dy = baseDY + (gp.y - startY);
                if (axisLock === 0 && (Math.abs(dx) > lockRoot.u(12) || Math.abs(dy - baseDY) > lockRoot.u(12))) {
                    axisLock = (Math.abs(dx) >= Math.abs(dy - baseDY)) ? 1 : 2;
                }
                if (axisLock === 1) {
                    lockRoot.dragDX = dx;
                    lockRoot.dragDY = 0;
                } else if (axisLock === 2) {
                    lockRoot.dragDX = 0;
                    lockRoot.dragDY = dy;
                } else {
                    lockRoot.dragDX = dx;
                    lockRoot.dragDY = dy;
                }
                var dist = Math.sqrt(lockRoot.dragDX * lockRoot.dragDX + lockRoot.dragDY * lockRoot.dragDY);
                var thresh = (lockRoot.dockAllowed && axisLock === 2 && dy < 0) ? lockRoot.u(150) : lockRoot.u(78);
                if (!lockRoot.hapticCrossed && dist > thresh) {
                    lockRoot.hapticCrossed = true;
                    haptics.tick();
                } else if (lockRoot.hapticCrossed && dist < thresh - lockRoot.u(18)) {
                    lockRoot.hapticCrossed = false;
                }
            }
            onReleased: {
                var gp = mapToItem(lockRoot, mouse.x, mouse.y);
                var dx = lockRoot.dragDX;
                var dy = lockRoot.dragDY;
                var moved = Math.abs(gp.x - startX) + Math.abs(gp.y - startY);
                if (moved < lockRoot.iu(14)) {
                    if (lockRoot.quickLaunchOpen) {
                        lockRoot.quickLaunchOpen = false;
                        lockRoot.dragDX = 0;
                        lockRoot.dragDY = 0;
                    } else {
                        // Authentic Nokia N9 tap-to-bounce physical hint!
                        lockRoot.dragDX = 0;
                        lockRoot.dragDY = 0;
                        lockRoot.triggerTapBounce(gp.x);
                    }
                    return;
                }
                // Short deliberate upward pull from bottom/lock sheet -> latch 4-Icon Quick Launch Bar!
                var speedY = Math.abs(velY);
                var speedX = Math.abs(velX);
                if (lockRoot.dockAllowed && axisLock === 2 && dy <= -lockRoot.u(36) && dy >= -lockRoot.u(150) && speedY < 0.85) {
                    haptics.tick();
                    lockRoot.quickLaunchOpen = true;
                    lockRoot.dragDX = 0;
                    lockRoot.dragDY = -lockRoot.dockH;
                    return;
                }
                // Authentic Nokia N9 4-way unlock (Left, Right, Up, OR Down!) with distance OR velocity flick!
                var horizCommit = (Math.abs(dx) > lockRoot.u(85)) || (Math.abs(dx) > lockRoot.u(36) && speedX > 0.55);
                var vertUpCommit = (dy < -lockRoot.u(150)) || (dy < -lockRoot.u(55) && velY < -0.75);
                var vertDownCommit = (dy > lockRoot.u(105)) || (dy > lockRoot.u(42) && velY > 0.60);
                if (horizCommit || vertUpCommit || vertDownCommit) {
                    lockRoot.quickLaunchOpen = false;
                    if (axisLock === 1 || Math.abs(dx) >= Math.abs(dy)) {
                        lockRoot.dragDX = dx >= 0 ? lockRoot.width : -lockRoot.width;
                        lockRoot.dragDY = 0;
                    } else {
                        lockRoot.dragDX = 0;
                        lockRoot.dragDY = dy < 0 ? -lockRoot.height : lockRoot.height;
                    }
                    unlockDispatch.restart();
                } else {
                    lockRoot.quickLaunchOpen = false;
                    lockRoot.dragDX = 0;
                    lockRoot.dragDY = 0;
                }
            }
            onCanceled: {
                lockRoot.quickLaunchOpen = false;
                lockRoot.dragDX = 0;
                lockRoot.dragDY = 0;
            }
        }

        Timer {
            id: unlockDispatch
            interval: 245
            repeat: false
            onTriggered: {
                var actNotif = lockRoot.pendingNotifObj;
                lockRoot.pendingNotifObj = null;
                lockRoot.unlockedHidden = true;
                Lipstick.compositor.unlock();
                if (actNotif && actNotif.actionInvoked) {
                    actNotif.actionInvoked("default");
                }
            }
        }

        // =====================================================================
        // LOWER-LEFT BLANCO MPRIS MUSIC & NOTIFICATION ITEMS
        // =====================================================================
        Column {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: Math.max(lockRoot.iu(20), Math.round(MeFishConfig.bottomCornerRadius * 0.35))
            anchors.rightMargin: Math.max(lockRoot.iu(20), Math.round(MeFishConfig.bottomCornerRadius * 0.35))
            anchors.bottomMargin: Math.max(lockRoot.iu(28), Math.round(MeFishConfig.bottomCornerRadius * 0.42))
            spacing: lockRoot.iu(8)
            z: 10

            Rectangle {
                visible: !lockRoot.isLpm && (MeFishSystem.mediaPlaying || MeFishSystem.mediaTitle.length > 0)
                width: Math.min(parent.width, lockRoot.iu(440))
                height: lockRoot.iu(62)
                radius: lockRoot.u(4)
                color: "#D9000000"

                Image {
                    id: lkMusicIcon
                    x: lockRoot.iu(12)
                    anchors.verticalCenter: parent.verticalCenter
                    width: lockRoot.iu(38)
                    height: width
                    source: lkTheme.art("n9_app_music")
                    smooth: true
                }

                Column {
                    anchors.left: lkMusicIcon.right
                    anchors.leftMargin: lockRoot.iu(12)
                    anchors.right: lkMusicBtns.left
                    anchors.rightMargin: lockRoot.iu(8)
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        width: parent.width
                        text: MeFishSystem.mediaTitle
                        color: "#FFFFFF"
                        font.family: lkTheme.fontBold
                        font.bold: true
                        font.pixelSize: lockRoot.tu(18)
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: MeFishSystem.mediaArtist
                        color: "#AEAEAE"
                        font.family: lkTheme.fontLight
                        font.pixelSize: lockRoot.tu(15)
                        elide: Text.ElideRight
                    }
                }

                Row {
                    id: lkMusicBtns
                    anchors.right: parent.right
                    anchors.rightMargin: lockRoot.iu(12)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: lockRoot.iu(10)

                    Image {
                        width: lockRoot.iu(30); height: width
                        source: lkTheme.art(MeFishSystem.mediaPlaying
                            ? (lkPlayMa.pressed ? "n9_media_pause_pressed" : "n9_media_pause")
                            : (lkPlayMa.pressed ? "n9_media_play_pressed" : "n9_media_play"))
                        smooth: true
                        MouseArea { id: lkPlayMa; anchors.fill: parent; onClicked: { haptics.tick(); if (lockRoot._mpris) lockRoot._mpris.playPause(); } }
                    }
                    Image {
                        width: lockRoot.iu(30); height: width
                        source: lkTheme.art(lkNextMa.pressed ? "n9_media_next_pressed" : "n9_media_next")
                        smooth: true
                        MouseArea { id: lkNextMa; anchors.fill: parent; onClicked: { haptics.tick(); if (lockRoot._mpris) lockRoot._mpris.next(); } }
                    }
                }
            }

            Repeater {
                model: !lockRoot.isLpm ? lockNotifs : null
                delegate: Rectangle {
                    id: notifPill
                    readonly property QtObject nObj: modelData
                    readonly property bool showPill: index < 3 && nObj && ((nObj.summary && nObj.summary.length > 0) || (nObj.body && nObj.body.length > 0))
                    property real pillDragX: 0
                    visible: showPill
                    width: Math.min(parent.width, lockRoot.iu(440))
                    height: showPill ? lockRoot.iu(56) : 0
                    x: pillDragX
                    radius: lockRoot.u(4)
                    color: notifDragMa.pressed ? "#E6122436" : "#CC000000"
                    border.width: notifDragMa.pressed ? 1 : 0
                    border.color: "#4D4591FF"

                    Behavior on x { enabled: !notifDragMa.pressed; NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }

                    Image {
                        id: lkEvIcon
                        x: lockRoot.iu(12)
                        anchors.verticalCenter: parent.verticalCenter
                        width: lockRoot.iu(34)
                        height: width
                        sourceSize.width: width
                        sourceSize.height: width
                        source: lockRoot.blancoEventIcon(nObj)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    Column {
                        anchors.left: lkEvIcon.right
                        anchors.leftMargin: lockRoot.iu(12)
                        anchors.right: parent.right
                        anchors.rightMargin: lockRoot.iu(14)
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            width: parent.width
                            text: (nObj && nObj.summary && nObj.summary.length > 0) ? nObj.summary : (nObj ? (nObj.appName || "") : "")
                            color: "#FFFFFF"
                            font.family: lkTheme.fontBold
                            font.bold: true
                            font.pixelSize: lockRoot.tu(18)
                            elide: Text.ElideRight
                        }
                        Text {
                            visible: nObj && nObj.body && nObj.body.length > 0
                            width: parent.width
                            text: nObj ? (nObj.body || "") : ""
                            color: "#C8C8C8"
                            font.family: lkTheme.fontLight
                            font.pixelSize: lockRoot.tu(15)
                            elide: Text.ElideRight
                        }
                    }

                    // Official Nokia N9 User Guide (IDUG_MEEGO_SEC_KEYLOCK + DismissNotificationTransitionStyle):
                    // Drag any lock-screen notification horizontally toward left/right edge to unlock directly into that app!
                    MouseArea {
                        id: notifDragMa
                        anchors.fill: parent
                        preventStealing: true
                        property real sx: 0
                        property real lastX: 0
                        property double lastMs: 0
                        property real vx: 0
                        property bool crossed: false

                        onPressed: {
                            tapBounceAnim.stop();
                            lockRoot.bounceOffsetX = 0;
                            lockRoot.notifDragging = true;
                            var gp = mapToItem(lockRoot, mouse.x, mouse.y);
                            sx = gp.x;
                            lastX = gp.x;
                            lastMs = Date.now();
                            vx = 0;
                            crossed = false;
                        }
                        onPositionChanged: {
                            var gp = mapToItem(lockRoot, mouse.x, mouse.y);
                            var now = Date.now();
                            var dt = Math.max(1, now - lastMs);
                            vx = 0.6 * vx + 0.4 * ((gp.x - lastX) / dt);
                            lastX = gp.x;
                            lastMs = now;

                            var dx = gp.x - sx;
                            notifPill.pillDragX = dx * 0.65;
                            // DismissNotificationTransitionStyle delta-factor: 0.3333 gently peels lock sheet alongside!
                            lockRoot.dragDX = Math.max(-lockRoot.u(160), Math.min(lockRoot.u(160), dx * 0.3333));
                            if (!crossed && Math.abs(dx) > lockRoot.u(110)) {
                                crossed = true;
                                haptics.tick();
                            } else if (crossed && Math.abs(dx) < lockRoot.u(90)) {
                                crossed = false;
                            }
                        }
                        onReleased: {
                            lockRoot.notifDragging = false;
                            var gp = mapToItem(lockRoot, mouse.x, mouse.y);
                            var dx = gp.x - sx;
                            var commit = Math.abs(dx) > lockRoot.u(110) || (Math.abs(dx) > lockRoot.u(45) && Math.abs(vx) > 0.60);
                            if (commit) {
                                haptics.tick();
                                lockRoot.pendingNotifObj = notifPill.nObj;
                                notifPill.pillDragX = dx >= 0 ? lockRoot.width : -lockRoot.width;
                                lockRoot.dragDX = dx >= 0 ? lockRoot.width : -lockRoot.width;
                                lockRoot.dragDY = 0;
                                unlockDispatch.restart();
                            } else {
                                notifPill.pillDragX = 0;
                                lockRoot.dragDX = 0;
                                if (Math.abs(dx) < lockRoot.iu(12)) {
                                    lockRoot.triggerTapBounce(gp.x);
                                }
                            }
                        }
                        onCanceled: {
                            lockRoot.notifDragging = false;
                            notifPill.pillDragX = 0;
                            lockRoot.dragDX = 0;
                        }
                    }
                }
            }
        }
        } // end lockClipBody
    }
}
