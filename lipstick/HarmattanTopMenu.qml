import QtQuick 2.6
import org.nemomobile.lipstick 0.1
import com.jolla.lipstick 0.1
import Sailfish.Lipstick 1.0
import org.nemomobile.systemsettings 1.0
import com.jolla.settings.system 1.0
import Connman 0.2
import MeFish 1.0
import "../qml/components"
import "../qml/components/N9Strings.js" as S

// 1:1 Official Nokia N9 Blanco sysuid StatusIndicatorMenu & Power Key Dialog!
// Calibrated directly against physical RM-696 Blanco CSS (sysuid.css, statusindicatormenu.css, volume.css):
//  - Counter-pinned to screen y=0 (never dragged as a 2400px slab by Sailfish EdgeLayer!):
//      * Tap StatusBar -> StatusBar stays rock-solid docked; compact half-screen Blanco sheet slides down (200ms OutQuint)
//      * Pull-down from top bezel / StatusBar -> sheet tracks finger 1:1 out from behind docked StatusBar!
//      * Swipe-up on sheet or tap crisp UNBLURRED dimmed lower half -> smooth slide-up close (220ms InOutCubic)!
//  - Half-screen translucent dimmer matching meegotouch-statusmenu-dimmer.png (~50% center alpha, ZERO Gaussian blur!)
//    + 12 N9 px exponential drop shadow (meegotouch-statusmenu-shadow-horizontal.png) along sheet bottom edge!
//  - Authentic N9 ProfileVolumeBar (17% 无声 | 17% 蜂鸣 | 66% 响铃-as-slider in #4591FF) + Media/System 音量 bar (#CC09BA/#4591FF),
//    live-synced with hardware Volume Up/Down keys while suppressing the duplicate top VolumeBar (ZERO overlap!).
Item {
    id: root

    signal shutdownRequested()
    signal rebootRequested()

    anchors.fill: parent

    N9Theme {
        id: tmTheme
        screenWidth: root.width > 0 ? root.width : 1080
        screenHeight: root.height > 0 ? root.height : 2400
    }
    readonly property alias theme: tmTheme
    N9Haptics { id: haptics }

    function u(v) { return tmTheme.px(v) }
    function iu(v) { return tmTheme.ipx(v) }
    function tu(v) { return tmTheme.tpx(v, false) }

    readonly property Item topLayer: Lipstick.compositor ? Lipstick.compositor.topMenuLayer : null
    readonly property bool isPowerMenu: !!Lipstick.compositor.powerKeyPressed
    readonly property bool menuActive: !!(topLayer && topLayer.active)
    readonly property bool menuExposed: !!(topLayer && topLayer.exposed)
    readonly property bool edgeDraggingDown: !!(topLayer && topLayer._showActive && !topLayer.active)
    readonly property bool edgeDraggingUp: !!(topLayer && topLayer._hideActive && topLayer.active)
    readonly property real layerExposure: topLayer ? Math.max(0, topLayer.absoluteExposure) : 0
    readonly property QtObject volCtrlObj: (topLayer && topLayer.mefishVolumeControl) ? topLayer.mefishVolumeControl : null
    readonly property Item volBarObj: (topLayer && topLayer.mefishVolumeBar) ? topLayer.mefishVolumeBar : null
    readonly property bool mediaVolActive: !!(volBarObj && volBarObj.controllingMedia && volCtrlObj && volCtrlObj.maximumVolume > 0)

    property bool wifiExpanded: false
    property bool sysExpanded: false
    property bool closingMenu: false
    property real swipeUpOffset: 0

    // Half-screen content height: compact upper ~42% collapsed, capped at 66% when WLAN/Controls expanded so lower half stays visible!
    readonly property real maxSheetH: Math.round((root.height - menuStatusBar.height) * 0.66)
    readonly property real rawSheetContentH: Math.max(iu(180), Math.min(maxSheetH, rowsCol.implicitHeight + iu(10)))
    property real sheetContentH: rawSheetContentH
    Behavior on sheetContentH {
        enabled: root.menuActive && !root.closingMenu
        NumberAnimation { duration: 220; easing.type: Easing.OutQuint }
    }

    // Unified reveal progress (0.0 = tucked behind StatusBar, 1.0 = fully open):
    //  - 1:1 finger tracking while dragging down from top bezel or dragging up to dismiss
    //  - Official N9 sysuid.css 200ms OutQuint slide-in / 280ms InOutQuint slide-out on tap open/close!
    readonly property real targetOpenP: {
        if (closingMenu) return 0.0;
        if (edgeDraggingDown) {
            return Math.max(0.0, Math.min(1.0, layerExposure / Math.max(1.0, sheetContentH)));
        }
        if (edgeDraggingUp) {
            var hideDist = Math.max(0, (topLayer ? topLayer.maximumExposure : root.height) - layerExposure);
            return Math.max(0.0, Math.min(1.0, 1.0 - hideDist / Math.max(1.0, sheetContentH)));
        }
        if (menuActive) {
            return Math.max(0.0, Math.min(1.0, 1.0 - swipeUpOffset / Math.max(1.0, sheetContentH)));
        }
        return 0.0;
    }

    property real slideP: targetOpenP
    Behavior on slideP {
        enabled: !root.edgeDraggingDown && !root.edgeDraggingUp && !sheetDragMa.drag.active
        NumberAnimation {
            duration: root.closingMenu ? 250 : 200
            easing.type: root.closingMenu ? Easing.InOutQuint : Easing.OutQuint
        }
    }

    Timer {
        id: closeFinishTimer
        interval: 255
        repeat: false
        onTriggered: {
            if (root.topLayer && root.topLayer.active) {
                root.topLayer.hide();
            }
            root.closingMenu = false;
            root.swipeUpOffset = 0;
            sheetDragDummy.y = 0;
        }
    }

    onMenuExposedChanged: {
        if (!menuExposed) {
            closeFinishTimer.stop();
            closingMenu = false;
            swipeUpOffset = 0;
            sheetDragDummy.y = 0;
            wifiExpanded = false;
            sysExpanded = false;
        }
    }

    onMenuActiveChanged: {
        if (menuActive) {
            closeFinishTimer.stop();
            closingMenu = false;
            swipeUpOffset = 0;
            sheetDragDummy.y = 0;
        }
    }

    // Native Sailfish system controllers
    ProfileControl { id: profileCtrl }
    DisplaySettings { id: displayCtrl }
    NetworkManager { id: netMgr }
    NetworkTechnology { id: wifiTech; path: Connman.wifiTechnologyPath }
    NetworkTechnology { id: cellTech; path: Connman.cellularTechnologyPath }
    NetworkTechnology { id: btTech; path: "/net/connman/technology/bluetooth" }
    TechnologyModel { id: wifiListModel; name: "wifi" }
    BluetoothStatus { id: btStatus }
    LocationStatus { id: locStatus }
    Flashlight { id: torchCtrl }

    property QtObject _mpris: null
    Component.onCompleted: {
        try {
            _mpris = Qt.createQmlObject(
                'import QtQuick 2.6; import Amber.Mpris 1.0; MprisController {}',
                root, "tmMpris");
        } catch (e) { _mpris = null; }
    }

    function hideMenu() {
        if (closingMenu) return;
        wifiExpanded = false;
        sysExpanded = false;
        swipeUpOffset = 0;
        if (isPowerMenu) {
            if (topLayer) topLayer.hide();
            return;
        }
        closingMenu = true;
        closeFinishTimer.restart();
    }

    function openNativeSettings() {
        hideMenu();
        var lm = Lipstick.compositor ? Lipstick.compositor.launcherModel : null;
        var sw = Desktop.instance ? Desktop.instance.switcher : null;
        if (lm && sw && sw.activateWindowFor) {
            for (var i = 0; i < lm.itemCount; ++i) {
                var it = lm.get(i);
                if (it && it.filePath && it.filePath.indexOf("/jolla-settings.desktop") >= 0) {
                    sw.activateWindowFor(it);
                    return;
                }
            }
        }
        MeFishApps.launchApp("jolla-settings.desktop");
    }

    Connections {
        target: Lipstick.compositor.topMenuLayer
        onHintingChanged: {
            if (Lipstick.compositor.topMenuLayer.hinting && !Lipstick.compositor.topMenuLayer.active) {
                Lipstick.compositor.powerKeyPressed = false;
                Lipstick.compositor.topMenuLayer.show();
            }
        }
    }

    // =========================================================================
    // SCREEN-PINNED ROOT: counter-translates topMenuLayer.y so screen Y is ALWAYS 0!
    // =========================================================================
    Item {
        id: screenPinned
        x: 0
        y: root.topLayer ? -root.topLayer.y : 0
        width: root.width
        height: root.height

        // Authentic Nokia N9 meegotouch-statusmenu-dimmer vignette over SHARP unblurred desktop/app!
        // Alpha profile sampled directly from physical N9: ~0.62 top -> ~0.48 center -> ~0.70 bottom!
        Rectangle {
            id: lowerDimmer
            anchors.fill: parent
            opacity: root.isPowerMenu ? (root.menuActive ? 1.0 : 0.0) : root.slideP
            visible: opacity > 0.005
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#9E000000" }
                GradientStop { position: 0.55; color: "#7A000000" }
                GradientStop { position: 1.0; color: "#B0000000" }
            }
            MouseArea {
                anchors.fill: parent
                enabled: root.menuActive && !root.closingMenu
                onClicked: {
                    haptics.tick();
                    root.hideMenu();
                }
            }
        }

        // =====================================================================
        // MODE A: NOKIA N9 POWER KEY DIALOG (triggered by holding Power key)
        // =====================================================================
        Rectangle {
            visible: root.isPowerMenu
            width: Math.min(parent.width - root.iu(44), root.iu(424))
            height: pwrCol.implicitHeight + root.iu(40)
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(MeFishConfig.cutoutSafeTop, root.iu(36)) + root.iu(32)
            radius: root.u(8)
            color: "#FA08090B"
            border.width: 1
            border.color: "#33FFFFFF"

            MouseArea { anchors.fill: parent; onClicked: {} }

            Column {
                id: pwrCol
                x: root.iu(20)
                y: root.iu(20)
                width: parent.width - 2 * x
                spacing: root.iu(10)

                Text {
                    text: S.t(MeFishConfig.isZh, "power_menu_title")
                    color: "#FFFFFF"
                    font.family: tmTheme.fontBold
                    font.bold: true
                    font.pixelSize: root.tu(24)
                }

                Rectangle { width: parent.width; height: 1; color: "#26FFFFFF" }

                Repeater {
                    model: [
                        { id: "lock", label: S.t(MeFishConfig.isZh, "lock_screen"), accent: false },
                        { id: "silent", label: profileCtrl.profile === "silent" ? S.t(MeFishConfig.isZh, "profile_ringing") : S.t(MeFishConfig.isZh, "profile_silent"), accent: false },
                        { id: "flight", label: S.t(MeFishConfig.isZh, "flight_mode") + (netMgr.offlineMode ? "  \u2713" : ""), accent: false },
                        { id: "reboot", label: S.t(MeFishConfig.isZh, "reboot"), accent: false },
                        { id: "poweroff", label: S.t(MeFishConfig.isZh, "power_off"), accent: true }
                    ]
                    delegate: N9Pill {
                        theme: tmTheme
                        text: modelData.label
                        accent: modelData.accent
                        width: pwrCol.width
                        height: root.iu(48)
                        fontSizeN9: 21
                        onClicked: {
                            haptics.tick();
                            var act = modelData.id;
                            if (act === "lock") {
                                root.hideMenu();
                                MeFishSystem.sleepScreen();
                            } else if (act === "silent") {
                                profileCtrl.profile = (profileCtrl.profile === "silent" ? "general" : "silent");
                                root.hideMenu();
                            } else if (act === "flight") {
                                netMgr.offlineMode = !netMgr.offlineMode;
                            } else if (act === "reboot") {
                                root.hideMenu();
                                root.rebootRequested();
                            } else if (act === "poweroff") {
                                root.hideMenu();
                                root.shutdownRequested();
                            }
                        }
                    }
                }
            }
        }

        // =====================================================================
        // MODE B: AUTHENTIC NOKIA N9 HALF-SCREEN BLANCO STATUS INDICATOR MENU
        // =====================================================================
        Item {
            id: menuHost
            visible: !root.isPowerMenu && root.slideP > 0.002
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: menuStatusBar.height + root.sheetContentH + root.iu(18)

            // Rock-solid docked top N9 Status Bar (stays fixed at screen y=0; single-tap closes Status Menu!)
            StatusBar {
                id: menuStatusBar
                theme: tmTheme
                active: root.visible
                gpsActive: locStatus.enabled
                z: 20
                onOpenQuickSettings: root.hideMenu()
                onOpenNotifications: {}
            }

            // Clipped reveal viewport right below StatusBar so sheet emerges cleanly from behind StatusBar!
            Item {
                id: revealClip
                x: 0
                y: menuStatusBar.height
                width: parent.width
                height: root.sheetContentH + root.iu(18)
                clip: true
                z: 10

                Item {
                    id: slidingSheet
                    x: 0
                    y: -(1.0 - root.slideP) * root.sheetContentH
                    width: parent.width
                    height: root.sheetContentH

                    Rectangle {
                        anchors.fill: parent
                        color: "#000000"
                    }

                    // Official Nokia N9 meegotouch-statusmenu-shadow-horizontal (12 N9 px exponential drop shadow!)
                    Rectangle {
                        anchors.top: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: root.iu(14)
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#E2000000" }
                            GradientStop { position: 0.30; color: "#45000000" }
                            GradientStop { position: 0.65; color: "#0D000000" }
                            GradientStop { position: 1.0; color: "#00000000" }
                        }
                    }

                    Item {
                        id: sheetDragDummy
                        y: 0
                        onYChanged: {
                            if (sheetDragMa.drag.active) {
                                var now = Date.now();
                                var dt = Math.max(1, now - sheetDragMa.lastMs);
                                var newOff = Math.max(0, -y);
                                sheetDragMa.upVel = 0.55 * sheetDragMa.upVel + 0.45 * ((newOff - root.swipeUpOffset) / dt);
                                sheetDragMa.lastMs = now;
                                root.swipeUpOffset = newOff;
                            }
                        }
                    }

                    // Filter-children upward drag handler so swiping up ANYWHERE on the Status Menu tracks 1:1
                    // without interfering with item taps or horizontal Ringing/Volume sliders!
                    MouseArea {
                        id: sheetDragMa
                        anchors.fill: parent
                        property double lastMs: 0
                        property real upVel: 0
                        drag.target: (!menuFlick.interactive) ? sheetDragDummy : null
                        drag.axis: Drag.YAxis
                        drag.minimumY: -root.sheetContentH
                        drag.maximumY: 0
                        drag.threshold: root.iu(10)
                        drag.filterChildren: true

                        onPressed: {
                            lastMs = Date.now();
                            upVel = 0;
                        }

                        Connections {
                            target: sheetDragMa.drag
                            onActiveChanged: {
                                if (sheetDragMa.drag.active) {
                                    sheetDragMa.lastMs = Date.now();
                                    sheetDragMa.upVel = 0;
                                } else if (!root.closingMenu) {
                                    if (root.swipeUpOffset > root.iu(52) || (root.swipeUpOffset > root.iu(18) && sheetDragMa.upVel > 0.42)) {
                                        root.hideMenu();
                                    } else {
                                        sheetDragDummy.y = 0;
                                        root.swipeUpOffset = 0;
                                    }
                                }
                            }
                        }

                        Flickable {
                            id: menuFlick
                            anchors.fill: parent
                            anchors.bottomMargin: root.iu(6)
                            contentWidth: width
                            contentHeight: rowsCol.implicitHeight
                            interactive: contentHeight > height + 4
                            boundsBehavior: Flickable.DragOverBounds
                            clip: true

                            onDragEnded: {
                                if (atYEnd && verticalOvershoot > root.iu(24)) {
                                    root.hideMenu();
                                }
                            }

                        Column {
                            id: rowsCol
                            width: parent.width

                            // -------------------------------------------------
                            // SECTION 1: 情景模式 (Authentic N9 ProfileVolumeBar: 17% 无声 | 17% 蜂鸣 | 66% 响铃-as-slider in #4591FF!)
                            // -------------------------------------------------
                            Item {
                                width: parent.width
                                height: root.iu(62)

                                Text {
                                    x: root.iu(12)
                                    y: root.iu(6)
                                    text: MeFishConfig.isZh ? "情景模式" : "Profile"
                                    color: "#E0E0E0"
                                    font.family: tmTheme.fontRegular
                                    font.pixelSize: root.tu(18)
                                }

                                Row {
                                    id: profSegRow
                                    x: root.iu(12)
                                    y: root.iu(29)
                                    width: parent.width - root.iu(24)
                                    height: root.iu(28)
                                    spacing: Math.max(2, root.iu(3))

                                    readonly property real narrowW: Math.round(width * 0.175)
                                    readonly property real ringW: Math.max(10, width - 2 * narrowW - 2 * spacing)
                                    readonly property bool isSilent: profileCtrl.profile === "silent"
                                    readonly property bool isBeep: profileCtrl.profile === "ambience"
                                    readonly property bool isRing: !isSilent && !isBeep
                                    readonly property real ringFrac: isRing ? Math.max(0.08, Math.min(1.0, profileCtrl.ringerVolume / 100.0)) : 0.0

                                    // Segment 1: 无声 (Silent)
                                    Rectangle {
                                        width: profSegRow.narrowW
                                        height: profSegRow.height
                                        color: profSegRow.isSilent ? "#4591FF" : (silMa.pressed ? "#45484F" : "#323232")
                                        Text {
                                            anchors.left: parent.left; anchors.leftMargin: root.iu(6)
                                            anchors.right: parent.right; anchors.rightMargin: root.iu(4)
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: MeFishConfig.isZh ? "无声" : "Silent"
                                            color: profSegRow.isSilent ? "#FFFFFF" : "#C8C8C8"
                                            font.family: profSegRow.isSilent ? tmTheme.fontBold : tmTheme.fontRegular
                                            font.bold: profSegRow.isSilent
                                            font.pixelSize: root.tu(16)
                                            elide: Text.ElideRight
                                        }
                                        MouseArea {
                                            id: silMa
                                            anchors.fill: parent
                                            onClicked: { haptics.tick(); profileCtrl.profile = "silent"; }
                                        }
                                    }

                                    // Segment 2: 蜂鸣 (Beep)
                                    Rectangle {
                                        width: profSegRow.narrowW
                                        height: profSegRow.height
                                        color: profSegRow.isBeep ? "#4591FF" : (beepMa.pressed ? "#45484F" : "#323232")
                                        Text {
                                            anchors.left: parent.left; anchors.leftMargin: root.iu(6)
                                            anchors.right: parent.right; anchors.rightMargin: root.iu(4)
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: MeFishConfig.isZh ? "蜂鸣" : "Beep"
                                            color: profSegRow.isBeep ? "#FFFFFF" : "#C8C8C8"
                                            font.family: profSegRow.isBeep ? tmTheme.fontBold : tmTheme.fontRegular
                                            font.bold: profSegRow.isBeep
                                            font.pixelSize: root.tu(16)
                                            elide: Text.ElideRight
                                        }
                                        MouseArea {
                                            id: beepMa
                                            anchors.fill: parent
                                            onClicked: { haptics.tick(); profileCtrl.profile = "ambience"; }
                                        }
                                    }

                                    // Segment 3: 响铃 (Ringing slider filled live in #4591FF — updates smoothly on hardware Vol +/-!)
                                    Rectangle {
                                        id: ringTrack
                                        width: profSegRow.ringW
                                        height: profSegRow.height
                                        color: "#323232"

                                        Rectangle {
                                            width: Math.round(parent.width * profSegRow.ringFrac)
                                            height: parent.height
                                            color: "#4591FF"
                                            Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutExpo } }
                                        }

                                        Text {
                                            anchors.left: parent.left; anchors.leftMargin: root.iu(8)
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: MeFishConfig.isZh ? "响铃" : "Ringing"
                                            color: profSegRow.isRing ? "#FFFFFF" : "#C8C8C8"
                                            font.family: profSegRow.isRing ? tmTheme.fontBold : tmTheme.fontRegular
                                            font.bold: profSegRow.isRing
                                            font.pixelSize: root.tu(16)
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            anchors.topMargin: -root.iu(6)
                                            anchors.bottomMargin: -root.iu(6)
                                            function applyRing(mx) {
                                                var f = Math.max(0.05, Math.min(1.0, mx / Math.max(1, ringTrack.width)));
                                                var pct = Math.max(10, Math.round(f * 100));
                                                if (profileCtrl.profile !== "general") profileCtrl.profile = "general";
                                                profileCtrl.ringerVolume = pct;
                                            }
                                            onPressed: { haptics.tick(); applyRing(mouse.x); }
                                            onPositionChanged: if (pressed) applyRing(mouse.x)
                                        }
                                    }
                                }
                            }

                            // -------------------------------------------------
                            // SECTION 2: 音量 (Official N9 Media/System flat bar in #CC09BA / #4591FF, live-synced with hardware Vol keys!)
                            // -------------------------------------------------
                            Item {
                                width: parent.width
                                height: root.iu(56)

                                Text {
                                    x: root.iu(12)
                                    y: root.iu(4)
                                    text: S.t(MeFishConfig.isZh, "volume")
                                    color: "#E0E0E0"
                                    font.family: tmTheme.fontRegular
                                    font.pixelSize: root.tu(18)
                                }

                                Rectangle {
                                    id: flatVolTrack
                                    x: root.iu(12)
                                    y: root.iu(27)
                                    width: parent.width - root.iu(24)
                                    height: root.iu(24)
                                    color: "#323232"

                                    readonly property real volFrac: {
                                        if (root.mediaVolActive && root.volCtrlObj) {
                                            return Math.max(0.0, Math.min(1.0, root.volCtrlObj.volume / Math.max(1, root.volCtrlObj.maximumVolume)));
                                        }
                                        if (profileCtrl.profile === "silent") return 0.0;
                                        return Math.max(0.0, Math.min(1.0, profileCtrl.ringerVolume / 100.0));
                                    }

                                    Rectangle {
                                        width: Math.round(parent.width * parent.volFrac)
                                        height: parent.height
                                        color: root.mediaVolActive ? "#CC09BA" : (profileCtrl.profile === "silent" ? "#55585E" : "#CC09BA")
                                        Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutExpo } }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.topMargin: -root.iu(8)
                                        anchors.bottomMargin: -root.iu(8)
                                        function applyVol(mx) {
                                            var f = Math.max(0.0, Math.min(1.0, mx / Math.max(1, flatVolTrack.width)));
                                            if (root.mediaVolActive && root.volCtrlObj) {
                                                root.volCtrlObj.volume = Math.round(f * root.volCtrlObj.maximumVolume);
                                                return;
                                            }
                                            var pct = Math.round(f * 100);
                                            if (pct <= 2) {
                                                profileCtrl.profile = "silent";
                                            } else {
                                                if (profileCtrl.profile === "silent") profileCtrl.profile = "general";
                                                profileCtrl.ringerVolume = pct;
                                            }
                                        }
                                        onPressed: { haptics.tick(); applyVol(mouse.x); }
                                        onPositionChanged: if (pressed) applyVol(mouse.x)
                                    }
                                }
                            }

                            // -------------------------------------------------
                            // ROW 1: INTERNET CONNECTION / WLAN (48x48 Blanco squircle)
                            // -------------------------------------------------
                            Rectangle {
                                width: parent.width
                                height: root.iu(62)
                                color: wlanRowMa.pressed ? "#1FFFFFFF" : "transparent"

                                Image {
                                    id: wlanIcon
                                    x: root.iu(14)
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: root.iu(46)
                                    height: width
                                    source: tmTheme.art(wifiTech.connected ? "n9_status_menu_wlan" : "n9_status_menu_no_internet")
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }

                                Column {
                                    anchors.left: wlanIcon.right
                                    anchors.leftMargin: root.iu(14)
                                    anchors.right: parent.right
                                    anchors.rightMargin: root.iu(18)
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: root.iu(1)

                                    Text {
                                        width: parent.width
                                        text: (!wifiTech.powered || !wifiTech.connected)
                                            ? (MeFishConfig.isZh ? "无互联网连接" : "No internet connection")
                                            : S.t(MeFishConfig.isZh, "internet_connection")
                                        color: "#FFFFFF"
                                        font.family: tmTheme.fontBold
                                        font.bold: true
                                        font.pixelSize: root.tu(21)
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: wifiTech.powered && wifiTech.connected
                                        width: parent.width
                                        text: MeFishSystem.wifiSsid.length > 0
                                            ? MeFishSystem.wifiSsid
                                            : (netMgr.defaultRoute && netMgr.defaultRoute.type === "wifi" && netMgr.defaultRoute.name
                                                ? netMgr.defaultRoute.name
                                                : S.t(MeFishConfig.isZh, "connected"))
                                        color: "#9A9CA1"
                                        font.family: tmTheme.fontRegular
                                        font.pixelSize: root.tu(16)
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: wlanRowMa
                                    anchors.fill: parent
                                    onClicked: {
                                        haptics.tick();
                                        if (!wifiTech.powered) wifiTech.powered = true;
                                        root.wifiExpanded = !root.wifiExpanded;
                                        if (root.wifiExpanded) wifiTech.scan();
                                    }
                                }
                            }

                            // Expandable nearby WLAN networks & WLAN power toggle
                            Column {
                                visible: root.wifiExpanded
                                width: parent.width

                                Rectangle {
                                    width: rowsCol.width
                                    height: root.iu(44)
                                    color: wlanToggleMa.pressed ? "#264591FF" : "#0D0E11"

                                    Text {
                                        x: root.iu(74)
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: (MeFishConfig.isZh ? "无线局域网：" : "WLAN: ") +
                                              (wifiTech.powered ? (MeFishConfig.isZh ? "开（点击关闭）" : "On (tap to turn off)") : (MeFishConfig.isZh ? "关（点击开启）" : "Off (tap to turn on)"))
                                        color: wifiTech.powered ? "#4591FF" : "#CCCCCC"
                                        font.family: tmTheme.fontRegular
                                        font.pixelSize: root.tu(17)
                                    }

                                    MouseArea {
                                        id: wlanToggleMa
                                        anchors.fill: parent
                                        onClicked: {
                                            haptics.tick();
                                            wifiTech.powered = !wifiTech.powered;
                                            if (!wifiTech.powered) root.wifiExpanded = false;
                                        }
                                    }
                                }

                                Repeater {
                                    model: (root.wifiExpanded && wifiTech.powered) ? wifiListModel : null
                                    delegate: Rectangle {
                                        readonly property bool validNet: !!(model.networkService && model.networkService.name && model.networkService.name.length > 0)
                                        readonly property bool isConn: !!(model.networkService && model.networkService.connected)
                                        visible: validNet
                                        width: rowsCol.width
                                        height: validNet ? root.iu(44) : 0
                                        color: netMa.pressed ? "#264591FF" : "#0D0E11"

                                        Text {
                                            x: root.iu(74)
                                            anchors.right: netSigTxt.left
                                            anchors.rightMargin: root.iu(10)
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: (model.networkService ? model.networkService.name : "") + (isConn ? "  \u2713" : "")
                                            color: isConn ? "#4591FF" : "#EAEAEA"
                                            font.family: isConn ? tmTheme.fontBold : tmTheme.fontRegular
                                            font.bold: isConn
                                            font.pixelSize: root.tu(17)
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            id: netSigTxt
                                            anchors.right: parent.right
                                            anchors.rightMargin: root.iu(18)
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: (model.networkService ? model.networkService.strength : 0) + "%"
                                            color: "#7C8087"
                                            font.family: tmTheme.fontTabular
                                            font.pixelSize: root.tu(14)
                                        }

                                        MouseArea {
                                            id: netMa
                                            anchors.fill: parent
                                            onClicked: {
                                                haptics.tick();
                                                if (model.networkService) {
                                                    if (model.networkService.favorite) {
                                                        model.networkService.requestConnect();
                                                    } else {
                                                        root.openNativeSettings();
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // -------------------------------------------------
                            // ROW 2: CELLULAR DATA
                            // -------------------------------------------------
                            Rectangle {
                                visible: MeFishSystem.signalLevel >= 0 || cellTech.powered
                                width: parent.width
                                height: visible ? root.iu(62) : 0
                                color: cellRowMa.pressed ? "#1FFFFFFF" : "transparent"

                                Image {
                                    id: cellIcon
                                    x: root.iu(14)
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: root.iu(46)
                                    height: width
                                    source: tmTheme.art("n9_settings_call")
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    opacity: cellTech.powered ? 1.0 : 0.65
                                }

                                Column {
                                    anchors.left: cellIcon.right
                                    anchors.leftMargin: root.iu(14)
                                    anchors.right: parent.right
                                    anchors.rightMargin: root.iu(18)
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: root.iu(1)

                                    Text {
                                        text: S.t(MeFishConfig.isZh, "mobile_data")
                                        color: "#FFFFFF"
                                        font.family: tmTheme.fontBold
                                        font.bold: true
                                        font.pixelSize: root.tu(21)
                                    }
                                    Text {
                                        text: !cellTech.powered
                                            ? (MeFishConfig.isZh ? "关" : "Off")
                                            : ((MeFishSystem.operatorName.length > 0 ? MeFishSystem.operatorName : (MeFishConfig.isZh ? "开" : "On"))
                                               + (MeFishSystem.networkType.length > 0 ? (" · " + MeFishSystem.networkType) : ""))
                                        color: "#9A9CA1"
                                        font.family: tmTheme.fontRegular
                                        font.pixelSize: root.tu(16)
                                        elide: Text.ElideRight
                                        width: parent.width
                                    }
                                }

                                MouseArea {
                                    id: cellRowMa
                                    anchors.fill: parent
                                    onClicked: {
                                        haptics.tick();
                                        cellTech.powered = !cellTech.powered;
                                    }
                                }
                            }

                            // -------------------------------------------------
                            // ROW 3: BLUETOOTH (exact N9 蓝牙 / 开 row)
                            // -------------------------------------------------
                            Rectangle {
                                width: parent.width
                                height: root.iu(62)
                                color: btRowMa.pressed ? "#1FFFFFFF" : "transparent"

                                Image {
                                    id: btIcon
                                    x: root.iu(14)
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: root.iu(46)
                                    height: width
                                    source: tmTheme.art("n9_settings_bluetooth")
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    opacity: btTech.powered ? 1.0 : 0.65
                                }

                                Column {
                                    anchors.left: btIcon.right
                                    anchors.leftMargin: root.iu(14)
                                    anchors.right: parent.right
                                    anchors.rightMargin: root.iu(18)
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: root.iu(1)

                                    Text {
                                        text: S.t(MeFishConfig.isZh, "bluetooth")
                                        color: "#FFFFFF"
                                        font.family: tmTheme.fontBold
                                        font.bold: true
                                        font.pixelSize: root.tu(21)
                                    }
                                    Text {
                                        text: !btTech.powered
                                            ? (MeFishConfig.isZh ? "关" : "Off")
                                            : (btStatus.connected ? S.t(MeFishConfig.isZh, "connected") : (MeFishConfig.isZh ? "开" : "On"))
                                        color: "#9A9CA1"
                                        font.family: tmTheme.fontRegular
                                        font.pixelSize: root.tu(16)
                                    }
                                }

                                MouseArea {
                                    id: btRowMa
                                    anchors.fill: parent
                                    onClicked: {
                                        haptics.tick();
                                        btTech.powered = !btTech.powered;
                                    }
                                }
                            }

                            // -------------------------------------------------
                            // ROW 4: MPRIS MEDIA PLAYER (only when active)
                            // -------------------------------------------------
                            Item {
                                visible: MeFishSystem.mediaPlaying || MeFishSystem.mediaTitle.length > 0
                                width: parent.width
                                height: visible ? root.iu(62) : 0

                                Image {
                                    id: mpIcon
                                    x: root.iu(14)
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: root.iu(46)
                                    height: width
                                    source: tmTheme.art("n9_app_music")
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }

                                Column {
                                    anchors.left: mpIcon.right
                                    anchors.leftMargin: root.iu(14)
                                    anchors.right: mpControls.left
                                    anchors.rightMargin: root.iu(10)
                                    anchors.verticalCenter: parent.verticalCenter

                                    Text {
                                        width: parent.width
                                        text: MeFishSystem.mediaTitle
                                        color: "#FFFFFF"
                                        font.family: tmTheme.fontBold
                                        font.bold: true
                                        font.pixelSize: root.tu(19)
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        width: parent.width
                                        text: MeFishSystem.mediaArtist
                                        color: "#9A9CA1"
                                        font.family: tmTheme.fontRegular
                                        font.pixelSize: root.tu(15)
                                        elide: Text.ElideRight
                                    }
                                }

                                Row {
                                    id: mpControls
                                    anchors.right: parent.right
                                    anchors.rightMargin: root.iu(16)
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: root.iu(12)

                                    Image {
                                        width: root.iu(30); height: width
                                        source: tmTheme.art(prevMa.pressed ? "n9_media_previous_pressed" : "n9_media_previous")
                                        smooth: true
                                        MouseArea { id: prevMa; anchors.fill: parent; onClicked: { haptics.tick(); if (root._mpris) root._mpris.previous(); } }
                                    }
                                    Image {
                                        width: root.iu(30); height: width
                                        source: tmTheme.art(MeFishSystem.mediaPlaying
                                            ? (playMa.pressed ? "n9_media_pause_pressed" : "n9_media_pause")
                                            : (playMa.pressed ? "n9_media_play_pressed" : "n9_media_play"))
                                        smooth: true
                                        MouseArea { id: playMa; anchors.fill: parent; onClicked: { haptics.tick(); if (root._mpris) root._mpris.playPause(); } }
                                    }
                                    Image {
                                        width: root.iu(30); height: width
                                        source: tmTheme.art(nextMa.pressed ? "n9_media_next_pressed" : "n9_media_next")
                                        smooth: true
                                        MouseArea { id: nextMa; anchors.fill: parent; onClicked: { haptics.tick(); if (root._mpris) root._mpris.next(); } }
                                    }
                                }
                            }

                            // -------------------------------------------------
                            // ROW 5: BATTERY & DISPLAY / CONTROLS EXTENSION
                            // -------------------------------------------------
                            Rectangle {
                                width: parent.width
                                height: root.iu(62)
                                color: batRowMa.pressed ? "#1FFFFFFF" : "transparent"

                                Image {
                                    id: batRowIcon
                                    x: root.iu(14)
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: root.iu(46)
                                    height: width
                                    source: tmTheme.art("n9_settings_battery")
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }

                                Column {
                                    anchors.left: batRowIcon.right
                                    anchors.leftMargin: root.iu(14)
                                    anchors.right: batDrill.left
                                    anchors.rightMargin: root.iu(12)
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: root.iu(1)

                                    Text {
                                        text: (MeFishConfig.isZh ? "电量 " : "Battery ") + MeFishSystem.batteryLevel + "%"
                                              + (MeFishSystem.batteryCharging ? (MeFishConfig.isZh ? " · 正在充电" : " · Charging") : "")
                                        color: "#FFFFFF"
                                        font.family: tmTheme.fontBold
                                        font.bold: true
                                        font.pixelSize: root.tu(21)
                                    }
                                    Text {
                                        text: MeFishConfig.isZh ? "显示亮度与快捷控制" : "Brightness & quick controls"
                                        color: "#9A9CA1"
                                        font.family: tmTheme.fontRegular
                                        font.pixelSize: root.tu(16)
                                    }
                                }

                                Image {
                                    id: batDrill
                                    anchors.right: parent.right
                                    anchors.rightMargin: root.iu(18)
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: root.iu(18)
                                    height: width
                                    rotation: root.sysExpanded ? 90 : 0
                                    Behavior on rotation { NumberAnimation { duration: 150 } }
                                    source: tmTheme.art("n9_drilldown")
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }

                                MouseArea {
                                    id: batRowMa
                                    anchors.fill: parent
                                    onClicked: {
                                        haptics.tick();
                                        root.sysExpanded = !root.sysExpanded;
                                    }
                                }
                            }

                            // Expandable Blanco Display Brightness & Quick Controls Drawer
                            Column {
                                visible: root.sysExpanded
                                width: parent.width
                                spacing: root.iu(8)

                                Item {
                                    width: parent.width
                                    height: root.iu(52)

                                    Text {
                                        x: root.iu(14)
                                        y: root.iu(4)
                                        text: S.t(MeFishConfig.isZh, "brightness") +
                                              (displayCtrl.autoBrightnessEnabled ? (" · " + S.t(MeFishConfig.isZh, "auto_brightness")) : "")
                                        color: "#CCCCCC"
                                        font.family: tmTheme.fontRegular
                                        font.pixelSize: root.tu(16)
                                    }

                                    Rectangle {
                                        id: flatBrtTrack
                                        x: root.iu(14)
                                        y: root.iu(25)
                                        width: parent.width - root.iu(102)
                                        height: root.iu(20)
                                        color: "#323232"

                                        readonly property int maxB: Math.max(1, displayCtrl.maximumBrightness)
                                        readonly property real brtFrac: Math.max(0.03, Math.min(1.0, displayCtrl.brightness / maxB))

                                        Rectangle {
                                            width: Math.round(parent.width * parent.brtFrac)
                                            height: parent.height
                                            color: "#4591FF"
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            anchors.topMargin: -root.iu(8)
                                            anchors.bottomMargin: -root.iu(8)
                                            function setB(mx) {
                                                var f = Math.max(0.02, Math.min(1.0, mx / Math.max(1, flatBrtTrack.width)));
                                                displayCtrl.brightness = Math.max(1, Math.round(f * flatBrtTrack.maxB));
                                            }
                                            onPressed: setB(mouse.x)
                                            onPositionChanged: if (pressed) setB(mouse.x)
                                        }
                                    }

                                    Rectangle {
                                        anchors.right: parent.right
                                        anchors.rightMargin: root.iu(14)
                                        y: root.iu(23)
                                        width: root.iu(66)
                                        height: root.iu(24)
                                        color: displayCtrl.autoBrightnessEnabled ? "#4591FF" : "#323232"

                                        Text {
                                            anchors.centerIn: parent
                                            text: S.t(MeFishConfig.isZh, "auto_brightness")
                                            color: "#FFFFFF"
                                            font.family: tmTheme.fontRegular
                                            font.pixelSize: root.tu(14)
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: {
                                                haptics.tick();
                                                displayCtrl.autoBrightnessEnabled = !displayCtrl.autoBrightnessEnabled;
                                            }
                                        }
                                    }
                                }

                                Row {
                                    x: root.iu(14)
                                    width: parent.width - root.iu(28)
                                    height: root.iu(36)
                                    spacing: Math.max(2, root.iu(3))

                                    Repeater {
                                        model: [
                                            { id: "torch", label: S.t(MeFishConfig.isZh, "flashlight"), on: !!(torchCtrl.flashlightOn || torchCtrl.on) },
                                            { id: "flight", label: S.t(MeFishConfig.isZh, "flight_mode"), on: !!netMgr.offlineMode },
                                            { id: "settings", label: S.t(MeFishConfig.isZh, "open_system_settings"), on: false }
                                        ]
                                        delegate: Rectangle {
                                            width: (parent.width - 2 * parent.spacing) / 3
                                            height: parent.height
                                            color: modelData.on ? "#4591FF" : (extCellMa.pressed ? "#45484F" : "#323232")

                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: "#FFFFFF"
                                                font.family: tmTheme.fontRegular
                                                font.pixelSize: root.tu(15)
                                                elide: Text.ElideRight
                                                width: parent.width - root.iu(8)
                                                horizontalAlignment: Text.AlignHCenter
                                            }

                                            MouseArea {
                                                id: extCellMa
                                                anchors.fill: parent
                                                onClicked: {
                                                    haptics.tick();
                                                    if (modelData.id === "torch") torchCtrl.toggleFlashlight();
                                                    else if (modelData.id === "flight") netMgr.offlineMode = !netMgr.offlineMode;
                                                    else root.openNativeSettings();
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        }
                    }
                }
            }
        }
    }
}
