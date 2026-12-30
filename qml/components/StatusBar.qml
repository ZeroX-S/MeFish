import QtQuick 2.6
import MeFish 1.0
import "N9Strings.js" as S

// Authentic Nokia N9 Harmattan StatusBar (sysuid statusarea.css) upgraded for Sailfish OS:
// 36 N9 px tall (or Note12 cutout bandHeight), camera punch-hole & rounded-corner safe,
// Battery + Signal + 5G/4G/3.5G/3G/GSM RAT + Roaming + Carrier + Wi-Fi activity + Bluetooth + GPS +
// Unseen notifier + Silent + Alarm + Tabular Clock, plus green breathing Ongoing Call bar.
Item {
    id: bar

    property var theme
    property bool notifier: false
    property bool gpsActive: false
    property bool ongoingCall: false
    property bool active: true
    property bool transparentBg: false
    property bool showClock: true
    property bool feedbackEnabled: true

    signal openQuickSettings()
    signal openNotifications()
    signal returnToCall()

    N9Haptics { id: barHaptics }

    readonly property real k: Math.max(0.7, Math.min(1.6, MeFishConfig.statusBarScale))
    function px(v) { return (theme ? theme.px(v) : v * 2.25) * k }
    function ipx(v) { return Math.round(px(v)) }

    // Adaptive display cutout & rounded-corner geometry:
    // Supports flat/non-cutout screens (Pixel 3a XL, N9), center punch-hole / waterdrop / wide notches (Note 12),
    // left-corner punch-holes, right-corner punch-holes, and arbitrary OLED corner radii!
    readonly property bool hasTopCutout: MeFishConfig.cutoutW > 0 && MeFishConfig.cutoutSafeTop > 0
    readonly property real cutoutBottom: hasTopCutout ? MeFishConfig.cutoutSafeTop : 0
    readonly property real bandHeight: hasTopCutout ? (cutoutBottom + ipx(2)) : 0
    readonly property real baseBarHeight: Math.max(ipx(36), bandHeight)
    readonly property real callStripH: ongoingCall ? ipx(30) : 0
    readonly property real barHeight: baseBarHeight + callStripH
    readonly property real iconH: px(15)
    readonly property real gap: px(5.5)
    readonly property real rowMidY: (hasTopCutout && MeFishConfig.cutoutY < baseBarHeight)
        ? Math.max(iconH * 0.72, Math.min(baseBarHeight - iconH * 0.72, MeFishConfig.cutoutY + MeFishConfig.cutoutH * 0.5))
        : (baseBarHeight * 0.5)

    // True circular chord inset at icon top edge y = (rowMidY - iconH * 0.55) for top corner radius R
    readonly property real cornerChordPad: {
        var r = MeFishConfig.cornerRadius;
        var topY = Math.max(2, rowMidY - iconH * 0.55);
        if (r <= 0 || topY >= r) return 0;
        var dy = r - topY;
        return Math.ceil(r - Math.sqrt(Math.max(0, r * r - dy * dy))) + px(6);
    }
    readonly property real baseSidePad: Math.max(px(8), cornerChordPad, MeFishConfig.cornerRadius * 0.48)

    readonly property real cutoutCenterX: hasTopCutout ? (MeFishConfig.cutoutX + MeFishConfig.cutoutW * 0.5) : -1
    readonly property bool hasLeftCutout: hasTopCutout && cutoutCenterX < width * 0.30
    readonly property bool hasRightCutout: hasTopCutout && cutoutCenterX > width * 0.70
    readonly property bool hasCenterHole: hasTopCutout && !hasLeftCutout && !hasRightCutout

    readonly property real leftPad: hasLeftCutout
        ? Math.max(baseSidePad, MeFishConfig.cutoutX + MeFishConfig.cutoutW + px(8))
        : baseSidePad
    readonly property real rightPad: hasRightCutout
        ? Math.max(baseSidePad, width - (MeFishConfig.cutoutX - px(8)))
        : baseSidePad

    readonly property real splitX: hasLeftCutout
        ? (leftPad + (width - leftPad - rightPad) * 0.58)
        : (hasRightCutout
            ? (leftPad + (width - leftPad - rightPad) * 0.54)
            : (leftPad + (width - leftPad - rightPad) * 0.58))
    readonly property real holeL: hasCenterHole ? Math.max(leftPad, MeFishConfig.cutoutX - px(8)) : splitX
    readonly property real holeR: hasCenterHole ? Math.min(width - rightPad, MeFishConfig.cutoutX + MeFishConfig.cutoutW + px(8)) : splitX

    width: parent ? parent.width : 1080
    height: barHeight

    property int chargeFrame: 0
    property string clockText: formatClock()
    property bool tapPressed: false
    property bool tapDimHold: false

    Timer {
        id: minTapDimTimer
        interval: 150
        repeat: false
        onTriggered: bar.tapDimHold = false
    }

    function formatClock() {
        var d = new Date();
        var h = d.getHours();
        var m = d.getMinutes();
        return (h < 10 ? "0" : "") + h + ":" + (m < 10 ? "0" : "") + m;
    }

    function batteryArtName() {
        var lvl = MeFishSystem.batteryLevel;
        if (MeFishSystem.batteryCharging) {
            var base = Math.max(1, Math.min(8, Math.ceil(lvl / 12.5))) - 1;
            var step = ((base + chargeFrame) % 8) + 1;
            return "n9_status_battery" + step;
        }
        if (lvl <= 5) return "n9_status_battery_verylow";
        if (lvl <= 12) return "n9_status_battery_low";
        var idx = Math.max(1, Math.min(8, Math.ceil(lvl / 12.5)));
        return "n9_status_battery" + idx;
    }

    onVisibleChanged: if (visible) clockText = formatClock()
    onActiveChanged: if (active) clockText = formatClock()

    Timer {
        interval: MeFishSystem.batteryCharging ? 500 : 15000
        repeat: true
        triggeredOnStart: true
        running: bar.active && bar.visible
        onTriggered: {
            if (MeFishSystem.batteryCharging) bar.chargeFrame = (bar.chargeFrame + 1) % 8;
            bar.clockText = bar.formatClock();
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#000000"
        visible: !bar.transparentBg
    }

    // Left cluster: Battery, Signal, RAT (5G/4G/3.5G/3G), Roaming, Carrier, Wi-Fi
    Row {
        id: leftRow
        x: bar.leftPad
        y: bar.rowMidY - height * 0.5
        spacing: bar.gap
        width: Math.max(0, bar.holeL - bar.leftPad)
        clip: true
        opacity: (bar.tapPressed || bar.tapDimHold) ? 0.6 : 1.0

        readonly property real wifiReserve: MeFishSystem.wifiConnected ? (bar.iconH * 1.6 + bar.gap) : 0
        readonly property real roamReserve: (MeFishSystem.roaming && MeFishSystem.signalLevel >= 0) ? (bar.ipx(14) + bar.gap) : 0
        readonly property real baseIconsReserve: bar.iconH * 2.1 + (MeFishSystem.signalLevel !== -1 ? bar.iconH * 1.45 + bar.gap : 0) + (ratItem.visible ? ratItem.width + bar.gap : 0) + roamReserve + wifiReserve
        readonly property real opAvailWidth: Math.max(0, width - baseIconsReserve - bar.gap)

        Image {
            height: bar.iconH
            fillMode: Image.PreserveAspectFit
            anchors.verticalCenter: parent.verticalCenter
            source: "image://mefish-icon/status/" + bar.batteryArtName() + "/0"
            smooth: true
        }

        Image {
            visible: MeFishSystem.signalLevel !== -1
            height: bar.iconH
            fillMode: Image.PreserveAspectFit
            anchors.verticalCenter: parent.verticalCenter
            source: {
                var sig = MeFishSystem.signalLevel;
                if (sig === -3) return "image://mefish-icon/status/n9_status_flight_mode/0";
                if (sig === -2) return "image://mefish-icon/status/n9_status_no_simcard/0";
                var lv = Math.max(0, Math.min(4, sig));
                return "image://mefish-icon/status/n9_status_network" + (lv + 1) + "/4";
            }
            smooth: true
        }

        // Authentic N9 3.5G / 3G / GSM art, or crisp Nokia Pure Bold 4G / 5G badge when on LTE/NR!
        Item {
            id: ratItem
            readonly property string shownRat: MeFishConfig.demoMode ? "3.5G" : (MeFishSystem.wifiConnected ? "" : MeFishSystem.networkType)
            readonly property bool useArt: shownRat === "3.5G" || shownRat === "3G" || shownRat === "2G" || shownRat === "2.5G"
            visible: MeFishSystem.signalLevel >= 0 && shownRat.length > 0
            height: bar.iconH
            width: visible ? (useArt ? ratImg.implicitWidth * (bar.iconH / Math.max(1, ratImg.implicitHeight)) : ratTxt.implicitWidth + 2) : 0
            anchors.verticalCenter: parent.verticalCenter

            Image {
                id: ratImg
                visible: ratItem.useArt
                height: bar.iconH
                fillMode: Image.PreserveAspectFit
                source: {
                    if (ratItem.shownRat === "3.5G") return "image://mefish-icon/status/n9_status_35g/0";
                    if (ratItem.shownRat === "3G") return "image://mefish-icon/status/n9_status_3g/0";
                    return "image://mefish-icon/status/n9_status_gsm/0";
                }
                smooth: true
            }

            Text {
                id: ratTxt
                visible: !ratItem.useArt
                anchors.centerIn: parent
                text: ratItem.shownRat
                color: "#FFFFFF"
                font.family: theme ? theme.fontBold : "sans-serif"
                font.bold: true
                font.pixelSize: bar.ipx(13)
            }
        }

        // Roaming badge
        Rectangle {
            visible: MeFishSystem.roaming && MeFishSystem.signalLevel >= 0
            width: bar.ipx(14)
            height: bar.ipx(14)
            radius: bar.px(3)
            color: "#FFFFFF"
            anchors.verticalCenter: parent.verticalCenter
            Text {
                anchors.centerIn: parent
                text: "R"
                color: "#000000"
                font.family: theme ? theme.fontBold : "sans-serif"
                font.bold: true
                font.pixelSize: bar.ipx(10)
            }
        }

        Text {
            id: opLabel
            readonly property string shownOp: MeFishConfig.demoMode ? "Harmattan" : MeFishSystem.operatorName
            // Automatically collapses on narrow wide-notch ears so Wi-Fi & Signal never clip!
            visible: MeFishConfig.showOperator && MeFishSystem.signalLevel >= 0 && shownOp.length > 0 && leftRow.opAvailWidth >= bar.px(32)
            text: shownOp
            color: "#FFFFFF"
            font.family: theme ? theme.fontRegular : "sans-serif"
            font.pixelSize: bar.ipx(17)
            elide: Text.ElideRight
            maximumLineCount: 1
            width: Math.min(implicitWidth, leftRow.opAvailWidth)
            anchors.verticalCenter: parent.verticalCenter
        }

        Image {
            visible: MeFishSystem.wifiConnected
            height: bar.iconH
            fillMode: Image.PreserveAspectFit
            anchors.verticalCenter: parent.verticalCenter
            source: "image://mefish-icon/status/" + (MeFishSystem.wifiActive ? "n9_status_wlan_active" : "n9_status_wlan") + "/0"
            smooth: true
        }
    }

    // Right cluster: Notifier, Bluetooth, GPS, Silent, Alarm, Clock (right-aligned)
    Row {
        id: rightRow
        anchors.right: parent.right
        anchors.rightMargin: bar.rightPad
        y: bar.rowMidY - height * 0.5
        spacing: bar.gap
        layoutDirection: Qt.RightToLeft
        width: Math.max(0, bar.width - bar.rightPad - bar.holeR)
        clip: true
        opacity: (bar.tapPressed || bar.tapDimHold) ? 0.6 : 1.0

        Text {
            visible: bar.showClock
            text: bar.clockText
            color: "#FFFFFF"
            font.family: theme ? theme.fontTabular : "sans-serif"
            font.pixelSize: bar.ipx(18)
            anchors.verticalCenter: parent.verticalCenter
        }

        Image {
            visible: MeFishSystem.alarmActive
            height: bar.iconH
            fillMode: Image.PreserveAspectFit
            anchors.verticalCenter: parent.verticalCenter
            source: "image://mefish-icon/status/n9_status_alarm/0"
            smooth: true
        }

        Image {
            visible: MeFishSystem.silentMode
            height: bar.iconH
            fillMode: Image.PreserveAspectFit
            anchors.verticalCenter: parent.verticalCenter
            source: "image://mefish-icon/status/n9_status_silent/0"
            smooth: true
        }

        Image {
            visible: MeFishSystem.bluetoothEnabled
            height: bar.iconH
            fillMode: Image.PreserveAspectFit
            anchors.verticalCenter: parent.verticalCenter
            source: "image://mefish-icon/status/" + (MeFishSystem.bluetoothConnected ? "n9_status_bluetooth_active" : "n9_status_bluetooth") + "/0"
            smooth: true
        }

        Image {
            visible: bar.gpsActive
            height: bar.iconH
            fillMode: Image.PreserveAspectFit
            anchors.verticalCenter: parent.verticalCenter
            source: "image://mefish-icon/status/n9_status_gps_on/0"
            smooth: true
        }

        Image {
            visible: bar.notifier
            height: bar.iconH
            fillMode: Image.PreserveAspectFit
            anchors.verticalCenter: parent.verticalCenter
            source: "image://mefish-icon/status/n9_status_notifier/0"
            smooth: true
        }
    }

    // Authentic Harmattan green breathing Ongoing Call strip below status bar
    Rectangle {
        visible: bar.ongoingCall
        y: bar.baseBarHeight
        width: parent.width
        height: bar.callStripH
        color: "#46A026"

        SequentialAnimation on opacity {
            running: bar.ongoingCall && bar.visible
            loops: Animation.Infinite
            NumberAnimation { from: 1.0; to: 0.62; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { from: 0.62; to: 1.0; duration: 900; easing.type: Easing.InOutSine }
        }

        Text {
            anchors.centerIn: parent
            text: S.t(MeFishConfig.isZh, "ongoing_call")
            color: "#FFFFFF"
            font.family: theme ? theme.fontBold : "sans-serif"
            font.bold: true
            font.pixelSize: bar.ipx(15)
        }

        MouseArea {
            anchors.fill: parent
            z: 5
            onClicked: {
                if (bar.feedbackEnabled) barHaptics.tick();
                bar.returnToCall();
            }
        }
    }

    // Authentic Nokia N9 MStatusBarStyle (mstatusbarstyle.css):
    //  - use-swipe-gesture: false (Status Indicator Menu opens ONLY on single-tap, NEVER on pull-down!)
    //  - press-dim-factor: 0.6, minimum-tap-feedback-duration: 150, reactive-margin-bottom: 1.5mm
    //  - press-feedback + release-feedback tactile vibration via N9Haptics
    //  - If user drags downward from Home status area, delegates cleanly to Home pull-down (Search).
    MouseArea {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: bar.baseBarHeight + bar.ipx(6)
        property real downX: 0
        property real downY: 0
        property bool dragMoved: false
        property bool searchFired: false
        onPressed: {
            downX = mouse.x;
            downY = mouse.y;
            dragMoved = false;
            searchFired = false;
            if (bar.feedbackEnabled) {
                bar.tapPressed = true;
                bar.tapDimHold = true;
                minTapDimTimer.restart();
                barHaptics.press();
            }
        }
        onPositionChanged: {
            var dx = Math.abs(mouse.x - downX);
            var dy = mouse.y - downY;
            if (!dragMoved && (dx > bar.px(18) || Math.abs(dy) > bar.px(18))) {
                dragMoved = true;
                bar.tapPressed = false;
                bar.tapDimHold = false;
                minTapDimTimer.stop();
            }
            if (!searchFired && dy > bar.px(36) && dy > dx) {
                searchFired = true;
                bar.openNotifications();
            }
        }
        onReleased: {
            bar.tapPressed = false;
            if (!dragMoved && Math.abs(mouse.x - downX) <= bar.px(18) && Math.abs(mouse.y - downY) <= bar.px(18)) {
                if (bar.feedbackEnabled) barHaptics.tick();
                bar.openQuickSettings();
            } else {
                bar.tapDimHold = false;
                minTapDimTimer.stop();
            }
        }
        onCanceled: {
            bar.tapPressed = false;
            bar.tapDimHold = false;
            minTapDimTimer.stop();
            dragMoved = false;
        }
    }
}
