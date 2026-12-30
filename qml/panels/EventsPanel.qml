import QtQuick 2.6
import MeFish 1.0
import "../components"
import "../components/N9Math.js" as N9Math
import "../components/N9Strings.js" as S

// Nokia N9 SwipeEventsView upgraded for MeFish 2.0:
//  - Bilingual Date header + 120x87 N9 Weather widget
//  - Inline Harmattan MPRIS Now Playing card (Play/Pause/Next)
//  - Inline Sailfish Calendar Agenda & Active Clock Alarms
//  - Smart Grouped Notifications (expandable +N stack per app/sender, Clear pill, X dismiss)
//  - RSS / Atom / Social Feed section + Back to top pill + N9Haptics.
Item {
    id: panel

    property var theme
    property real bottomInset: 0
    property bool editMode: false
    property bool lipstickMode: false
    property var liveNotifications: []
    property var liveAgenda: [] // [{ title, timeText, allDay, color }]
    property var liveAlarms: [] // [{ title, timeText }]
    property bool moving: pannable.moving

    signal scrolled(real pos)
    signal openFeeds()
    signal openSettings()
    signal openWeatherSettings()
    signal invokeNotification(int notifId, string key)
    signal dismissNotification(int notifId, string key)
    signal clearNotifications()
    signal pullDownTriggered()
    signal emptyTapped(real gx, real gy)

    N9Haptics { id: haptics }

    // Dynamic Amber.Mpris controller for live Play/Pause/Next right on Today
    property QtObject _mprisCtrl: null
    Component.onCompleted: {
        try {
            _mprisCtrl = Qt.createQmlObject(
                'import QtQuick 2.6; import Amber.Mpris 1.0; MprisController {}',
                panel, "todayMpris");
        } catch (e) {
            _mprisCtrl = null;
        }
    }

    function hideToolbar() { editMode = false; }

    function onShown() {
        nowDate = new Date();
        MeFishWeather.refresh(false);
        MeFishFeed.markSeen();
        MeFishFeed.maybeAutoRefresh();
    }

    property var nowDate: new Date()
    property var expandedGroups: ({})
    readonly property real panelK: MeFishConfig.todayScale
    function u(v) { return (theme ? theme.px(v) : v * 2.25) * panelK }
    function iu(v) { return Math.round(u(v)) }
    function tu(v) { return Math.max(8, Math.round(u(v) * MeFishConfig.textScale)) }

    readonly property var rawNotifs: {
        if (MeFishConfig.demoMode) return MeFishFeed.demoNotifications;
        var out = [];
        for (var i = 0; i < liveNotifications.length; ++i) {
            var n = liveNotifications[i];
            if (!MeFishConfig.showOngoing && !n.clearable) continue;
            out.push(n);
        }
        return out;
    }

    // Group notifications by appName when >= 2 notifications come from the same app
    readonly property var shownNotifs: {
        if (MeFishConfig.demoMode || panel.editMode) return rawNotifs;
        var groups = {};
        var order = [];
        for (var i = 0; i < rawNotifs.length; ++i) {
            var n = rawNotifs[i];
            var gk = (n.appName && n.appName.length > 0) ? ("app:" + n.appName) : ("single:" + n.key);
            if (!groups[gk]) {
                groups[gk] = [];
                order.push(gk);
            }
            groups[gk].push(n);
        }
        var res = [];
        for (var j = 0; j < order.length; ++j) {
            var k = order[j];
            var arr = groups[k];
            if (arr.length === 1 || panel.expandedGroups[k]) {
                for (var m = 0; m < arr.length; ++m) {
                    var copy = {};
                    for (var p in arr[m]) copy[p] = arr[m][p];
                    copy.groupKey = arr.length > 1 ? k : "";
                    copy.groupExtra = 0;
                    res.push(copy);
                }
            } else {
                var head = {};
                for (var hp in arr[0]) head[hp] = arr[0][hp];
                head.groupKey = k;
                head.groupExtra = arr.length - 1;
                res.push(head);
            }
        }
        return res;
    }

    readonly property bool hasClearableNotifs: {
        for (var i = 0; i < rawNotifs.length; ++i) {
            if (rawNotifs[i].clearable) return true;
        }
        return false;
    }

    readonly property bool hasAgendaOrAlarms: !MeFishConfig.demoMode &&
        ((liveAgenda && liveAgenda.length > 0) || (liveAlarms && liveAlarms.length > 0))

    readonly property bool hasMprisCard: !MeFishConfig.demoMode &&
        (MeFishSystem.mediaPlaying || (_mprisCtrl && _mprisCtrl.currentService && _mprisCtrl.currentService.length > 0 &&
         MeFishSystem.mediaTitle.length > 0))

    readonly property var shownFeed: MeFishFeed.feedItems
    readonly property bool hasFeedSection: shownFeed.length > 0 || MeFishFeed.sources.length > 0

    property real scrollPos: 0
    readonly property bool showBackToTop: !editMode && shownFeed.length >= 5 && scrollPos > u(760)

    Timer {
        interval: 60000
        repeat: true
        running: panel.visible
        onTriggered: panel.nowDate = new Date()
    }

    N9Pannable {
        id: pannable
        anchors.fill: parent
        theme: panel.theme
        bottomInset: panel.bottomInset + (panel.editMode ? (theme ? theme.ipx(toolbar.barHeightN9) : 162) : 0)
        onScrolled: {
            panel.scrollPos = pos;
            panel.scrolled(pos * panel.panelK);
        }
        onPullDownTriggered: panel.pullDownTriggered()

        Item {
            id: colHost
            width: pannable.width
            height: Math.max(mainCol.implicitHeight + panel.u(48), pannable.height - pannable.bottomInset)

            MouseArea {
                anchors.fill: parent
                z: -1
                onPressAndHold: {
                    if (!panel.moving) {
                        haptics.hold();
                        panel.editMode = true;
                    }
                }
                onClicked: {
                    if (panel.editMode) panel.editMode = false;
                    else {
                        var pt = mapToItem(panel, mouse.x, mouse.y);
                        panel.emptyTapped(pt.x, pt.y);
                    }
                }
            }

            Column {
                id: mainCol
                x: panel.u(14)
                y: panel.u(24)
                width: colHost.width - panel.u(14)
                spacing: 0

                // ---- DateRow + Weather widget ----
                Item {
                    id: dateRow
                    width: parent.width
                    height: panel.iu(96)

                    Column {
                        x: panel.u(2)
                        y: panel.u(2)
                        width: parent.width - (MeFishWeather.hasData ? panel.u(144) : panel.u(16))

                        Text {
                            width: parent.width
                            height: panel.iu(46)
                            verticalAlignment: Text.AlignVCenter
                            text: S.formatDateDay(panel.nowDate, MeFishConfig.isZh && !MeFishConfig.demoMode)
                            color: "#FFFFFF"
                            font.family: theme ? theme.fontLight : "sans-serif"
                            font.pixelSize: panel.tu(40)
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            height: panel.iu(40)
                            verticalAlignment: Text.AlignVCenter
                            text: S.formatDateFull(panel.nowDate, MeFishConfig.isZh && !MeFishConfig.demoMode)
                            color: "#808080"
                            font.family: theme ? theme.fontLight : "sans-serif"
                            font.pixelSize: panel.tu(30)
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: wxBox.visible ? wxBox.left : parent.right
                        onPressAndHold: { haptics.hold(); panel.editMode = true; }
                        onClicked: {
                            if (panel.editMode) { panel.editMode = false; return; }
                            haptics.tick();
                            MeFishApps.launchCalendar();
                        }
                    }

                    Item {
                        id: wxBox
                        visible: MeFishWeather.hasData
                        width: panel.iu(120)
                        height: panel.iu(87)
                        x: parent.width - panel.u(14) - width
                        y: panel.u(4)

                        Rectangle {
                            anchors.fill: parent
                            radius: panel.u(8)
                            color: wxMouse.pressed ? "#1AFFFFFF" : "transparent"
                        }

                        Text {
                            x: panel.u(4)
                            y: panel.u(3)
                            width: parent.width - panel.u(8)
                            horizontalAlignment: Text.AlignHCenter
                            text: MeFishWeather.city
                            color: "#FFFFFF"
                            font.family: theme ? theme.fontBold : "sans-serif"
                            font.bold: true
                            font.pixelSize: panel.tu(16)
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            x: panel.u(4)
                            y: panel.u(28)
                            width: parent.width - panel.u(8)
                            height: Math.max(1, panel.u(1))
                            color: "#29FFFFFF"
                        }

                        Text {
                            x: panel.u(4)
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: panel.u(8)
                            text: MeFishWeather.temperature + "\u00B0"
                            color: "#FFFFFF"
                            font.family: theme ? theme.fontRegular : "sans-serif"
                            font.pixelSize: panel.tu(32)
                        }

                        Image {
                            width: panel.iu(48)
                            height: width
                            anchors.right: parent.right
                            anchors.rightMargin: panel.u(4)
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: panel.u(4)
                            source: MeFishWeather.iconUrl
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }

                        MouseArea {
                            id: wxMouse
                            anchors.fill: parent
                            onPressAndHold: { haptics.hold(); panel.editMode = true; }
                            onClicked: {
                                if (panel.editMode) { panel.editMode = false; return; }
                                haptics.tick();
                                panel.openWeatherSettings();
                            }
                        }
                    }
                }

                // ---- Inline Harmattan MPRIS Now Playing Card ----
                Item {
                    visible: panel.hasMprisCard
                    width: parent.width - panel.u(14)
                    height: visible ? panel.iu(84) : 0

                    Rectangle {
                        anchors.fill: parent
                        anchors.topMargin: panel.u(6)
                        anchors.bottomMargin: panel.u(6)
                        radius: panel.u(10)
                        color: "#1F2228"
                        border.width: 1
                        border.color: "#2EFFFFFF"

                        Image {
                            id: npIcon
                            x: panel.u(10)
                            anchors.verticalCenter: parent.verticalCenter
                            width: panel.iu(52)
                            height: width
                            source: theme ? theme.art("n9_app_music") : ""
                            smooth: true
                        }

                        Column {
                            anchors.left: npIcon.right
                            anchors.leftMargin: panel.u(12)
                            anchors.right: npBtns.left
                            anchors.rightMargin: panel.u(8)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: panel.u(2)

                            Text {
                                width: parent.width
                                text: MeFishSystem.mediaTitle.length > 0 ? MeFishSystem.mediaTitle : S.t(MeFishConfig.isZh, "now_playing")
                                color: "#FFFFFF"
                                font.family: theme ? theme.fontBold : "sans-serif"
                                font.bold: true
                                font.pixelSize: panel.tu(20)
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: MeFishSystem.mediaArtist
                                color: "#B8B8B8"
                                font.family: theme ? theme.fontLight : "sans-serif"
                                font.pixelSize: panel.tu(16)
                                elide: Text.ElideRight
                            }
                        }

                        Row {
                            id: npBtns
                            anchors.right: parent.right
                            anchors.rightMargin: panel.u(12)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: panel.u(12)

                            Image {
                                width: panel.iu(34)
                                height: width
                                source: theme ? theme.art(MeFishSystem.mediaPlaying
                                    ? (tdPlayMa.pressed ? "n9_media_pause_pressed" : "n9_media_pause")
                                    : (tdPlayMa.pressed ? "n9_media_play_pressed" : "n9_media_play")) : ""
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                MouseArea {
                                    id: tdPlayMa
                                    anchors.fill: parent
                                    anchors.margins: -panel.u(6)
                                    onClicked: {
                                        haptics.tick();
                                        if (panel._mprisCtrl) panel._mprisCtrl.playPause();
                                    }
                                }
                            }

                            Image {
                                width: panel.iu(34)
                                height: width
                                source: theme ? theme.art(tdNextMa.pressed ? "n9_media_next_pressed" : "n9_media_next") : ""
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                MouseArea {
                                    id: tdNextMa
                                    anchors.fill: parent
                                    anchors.margins: -panel.u(6)
                                    onClicked: {
                                        haptics.tick();
                                        if (panel._mprisCtrl) panel._mprisCtrl.next();
                                    }
                                }
                            }
                        }
                    }
                }

                // ---- Inline Sailfish Calendar Agenda & Enabled Alarms ----
                Rectangle {
                    visible: panel.hasAgendaOrAlarms
                    width: parent.width - panel.u(16)
                    x: panel.u(2)
                    height: Math.max(1, panel.iu(1))
                    color: "#3C3C3C"
                }

                Column {
                    visible: panel.hasAgendaOrAlarms
                    width: parent.width
                    spacing: 0

                    Repeater {
                        model: panel.hasAgendaOrAlarms ? panel.liveAlarms : []
                        delegate: Item {
                            width: mainCol.width
                            height: panel.iu(56)

                            Image {
                                id: almIcon
                                x: panel.u(6)
                                anchors.verticalCenter: parent.verticalCenter
                                width: panel.iu(36)
                                height: width
                                source: theme ? theme.art("n9_app_clock") : ""
                                smooth: true
                            }

                            Text {
                                anchors.left: almIcon.right
                                anchors.leftMargin: panel.u(14)
                                anchors.right: almTime.left
                                anchors.rightMargin: panel.u(8)
                                anchors.verticalCenter: parent.verticalCenter
                                text: (modelData.title && modelData.title.length > 0) ? modelData.title : S.t(MeFishConfig.isZh, "alarm_label")
                                color: "#FFFFFF"
                                font.family: theme ? theme.fontRegular : "sans-serif"
                                font.pixelSize: panel.tu(20)
                                elide: Text.ElideRight
                            }

                            Text {
                                id: almTime
                                anchors.right: parent.right
                                anchors.rightMargin: panel.u(16)
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.timeText || ""
                                color: "#4591FF"
                                font.family: theme ? theme.fontTabular : "sans-serif"
                                font.pixelSize: panel.tu(20)
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    haptics.tick();
                                    MeFishApps.launchApp("jolla-clock.desktop");
                                }
                            }
                        }
                    }

                    Repeater {
                        model: panel.hasAgendaOrAlarms ? panel.liveAgenda : []
                        delegate: Item {
                            width: mainCol.width
                            height: panel.iu(62)

                            Rectangle {
                                id: calStripe
                                x: panel.u(6)
                                anchors.verticalCenter: parent.verticalCenter
                                width: panel.iu(5)
                                height: panel.iu(40)
                                radius: width * 0.5
                                color: modelData.color || "#4591FF"
                            }

                            Column {
                                anchors.left: calStripe.right
                                anchors.leftMargin: panel.u(14)
                                anchors.right: parent.right
                                anchors.rightMargin: panel.u(16)
                                anchors.verticalCenter: parent.verticalCenter

                                Text {
                                    width: parent.width
                                    text: modelData.title || ""
                                    color: "#FFFFFF"
                                    font.family: theme ? theme.fontRegular : "sans-serif"
                                    font.pixelSize: panel.tu(20)
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: modelData.allDay ? S.t(MeFishConfig.isZh, "all_day") : (modelData.timeText || "")
                                    color: "#A8A8A8"
                                    font.family: theme ? theme.fontLight : "sans-serif"
                                    font.pixelSize: panel.tu(16)
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    haptics.tick();
                                    MeFishApps.launchCalendar();
                                }
                            }
                        }
                    }
                }

                // ---- Notifications Section ----
                Rectangle {
                    visible: panel.shownNotifs.length > 0
                    width: parent.width - panel.u(16)
                    x: panel.u(2)
                    height: Math.max(1, panel.iu(1))
                    color: "#3C3C3C"
                }

                Item {
                    visible: panel.shownNotifs.length > 0 && panel.hasClearableNotifs
                    width: parent.width
                    height: panel.iu(60)

                    Text {
                        x: panel.u(2)
                        y: panel.u(12)
                        text: S.t(MeFishConfig.isZh && !MeFishConfig.demoMode, "notifications")
                        color: "#646464"
                        font.family: theme ? theme.fontBold : "sans-serif"
                        font.bold: true
                        font.pixelSize: panel.tu(24)
                    }

                    N9Pill {
                        theme: panel.theme
                        text: S.t(MeFishConfig.isZh && !MeFishConfig.demoMode, "clear")
                        fontSizeN9: 20
                        width: panel.iu(160)
                        height: panel.iu(31)
                        x: parent.width - panel.u(14) - width
                        y: panel.u(12)
                        enabled: panel.hasClearableNotifs && !panel.editMode
                        onClicked: {
                            haptics.tick();
                            if (MeFishConfig.demoMode) MeFishFeed.clearDemoNotifications();
                            else panel.clearNotifications();
                        }
                    }
                }

                Repeater {
                    model: panel.shownNotifs
                    delegate: Item {
                        id: banner
                        readonly property var item: modelData
                        width: mainCol.width
                        height: Math.max(panel.iu(88), Math.min(panel.iu(148), textCol.implicitHeight + panel.iu(28)))

                        BorderImage {
                            anchors.fill: parent
                            anchors.rightMargin: panel.u(14)
                            anchors.topMargin: panel.u(4)
                            anchors.bottomMargin: panel.u(8)
                            visible: bannerMa.pressed && !panel.editMode
                            source: theme ? theme.art("n9_event_pressed") : ""
                            border { left: 16; top: 16; right: 16; bottom: 16 }
                        }

                        Rectangle {
                            id: bIcon
                            x: panel.u(2)
                            y: panel.u(14)
                            width: panel.iu(64)
                            height: width
                            radius: panel.u(12)
                            clip: true
                            color: "transparent"

                            Rectangle {
                                anchors.fill: parent
                                visible: (item.avatarC1 || "").length > 0
                                radius: parent.radius
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: item.avatarC1 || "#334455" }
                                    GradientStop { position: 1.0; color: item.avatarC2 || "#1a2430" }
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: item.avatarInitial || ""
                                    color: "#FFFFFF"
                                    font.family: theme ? theme.fontLight : "sans-serif"
                                    font.pixelSize: Math.round(panel.u(32))
                                }
                            }

                            Image {
                                anchors.fill: parent
                                visible: (item.avatarC1 || "").length === 0 && (item.iconUrl || "").length > 0
                                source: item.iconUrl || ""
                                fillMode: Image.PreserveAspectCrop
                                smooth: true
                            }

                            Image {
                                visible: (item.avatarC1 || "").length > 0 && (item.iconUrl || "").length > 0
                                width: panel.iu(26)
                                height: width
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                source: item.iconUrl || ""
                                smooth: true
                            }
                        }

                        Column {
                            id: textCol
                            x: panel.u(2 + 64 + 16)
                            y: panel.u(14)
                            width: parent.width - x - panel.u(14) - (groupBadge.visible ? groupBadge.width + panel.u(8) : 0)
                            spacing: panel.u(2)

                            Text {
                                width: parent.width
                                text: item.title || ""
                                color: "#FFFFFF"
                                font.family: theme ? theme.fontRegular : "sans-serif"
                                font.pixelSize: panel.tu(22)
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: (item.subtitle || "").length > 0
                                width: parent.width
                                text: item.subtitle || ""
                                color: "#C8C8C8"
                                font.family: theme ? theme.fontRegular : "sans-serif"
                                font.pixelSize: panel.tu(16)
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            Text {
                                width: parent.width
                                text: N9Math.formatEventTime(item.time)
                                color: "#C8C8C8"
                                font.family: theme ? theme.fontRegular : "sans-serif"
                                font.pixelSize: panel.tu(16)
                            }
                        }

                        // Expandable "+N" group stack pill
                        Rectangle {
                            id: groupBadge
                            visible: (item.groupExtra || 0) > 0 && !panel.editMode
                            anchors.right: parent.right
                            anchors.rightMargin: panel.u(16)
                            anchors.verticalCenter: parent.verticalCenter
                            height: panel.iu(28)
                            width: grpTxt.implicitWidth + panel.iu(18)
                            radius: height * 0.5
                            color: "#26FFFFFF"
                            border.width: 1
                            border.color: "#44FFFFFF"

                            Text {
                                id: grpTxt
                                anchors.centerIn: parent
                                text: "+" + (item.groupExtra || 0)
                                color: "#FFFFFF"
                                font.family: theme ? theme.fontBold : "sans-serif"
                                font.bold: true
                                font.pixelSize: panel.tu(15)
                            }
                        }

                        MouseArea {
                            id: bannerMa
                            anchors.fill: parent
                            onPressAndHold: { haptics.hold(); panel.editMode = true; }
                            onClicked: {
                                if (panel.editMode) { panel.editMode = false; return; }
                                haptics.tick();
                                if ((item.groupExtra || 0) > 0 && item.groupKey) {
                                    var next = {};
                                    for (var gk in panel.expandedGroups) next[gk] = panel.expandedGroups[gk];
                                    next[item.groupKey] = true;
                                    panel.expandedGroups = next;
                                    return;
                                }
                                if (!MeFishConfig.demoMode) {
                                    panel.invokeNotification(item.id || 0, item.key || "");
                                }
                            }
                        }

                        Item {
                            visible: panel.editMode && item.clearable
                            width: panel.iu(34)
                            height: width
                            x: bIcon.x + bIcon.width - width * 0.65
                            y: bIcon.y - height * 0.25
                            z: 30

                            Image {
                                anchors.fill: parent
                                source: theme ? theme.art("n9_close_thumbnail") : ""
                                smooth: true
                            }

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -panel.u(10)
                                onClicked: {
                                    haptics.tick();
                                    if (MeFishConfig.demoMode) MeFishFeed.dismissDemoNotification(item.key);
                                    else panel.dismissNotification(item.id || 0, item.key || "");
                                }
                            }
                        }
                    }
                }

                // ---- Feed Section ----
                Rectangle {
                    visible: panel.hasFeedSection
                    width: parent.width - panel.u(16)
                    x: panel.u(2)
                    height: Math.max(1, panel.iu(1))
                    color: "#3C3C3C"
                }

                Item {
                    visible: panel.hasFeedSection
                    width: parent.width
                    height: panel.iu(60)

                    Text {
                        x: panel.u(2)
                        y: panel.u(12)
                        text: S.t(MeFishConfig.isZh && !MeFishConfig.demoMode, "feed")
                        color: "#646464"
                        font.family: theme ? theme.fontBold : "sans-serif"
                        font.bold: true
                        font.pixelSize: panel.tu(24)
                    }

                    N9Pill {
                        theme: panel.theme
                        text: MeFishFeed.refreshing
                            ? S.t(MeFishConfig.isZh && !MeFishConfig.demoMode, "updating")
                            : S.t(MeFishConfig.isZh && !MeFishConfig.demoMode, "refresh")
                        fontSizeN9: 20
                        width: panel.iu(160)
                        height: panel.iu(31)
                        x: parent.width - panel.u(14) - width
                        y: panel.u(12)
                        enabled: !MeFishFeed.refreshing && !panel.editMode
                        onClicked: {
                            haptics.tick();
                            MeFishFeed.refresh();
                        }
                    }
                }

                Repeater {
                    model: panel.shownFeed
                    delegate: Column {
                        readonly property var fItem: modelData
                        width: mainCol.width

                        Rectangle {
                            visible: index > 0
                            x: panel.u(2)
                            width: parent.width - panel.u(16)
                            height: Math.max(1, panel.iu(1))
                            color: "#262626"
                        }

                        Item {
                            id: fRow
                            width: parent.width
                            height: Math.max(panel.iu(80), fTextCol.implicitHeight + panel.iu(20))

                            BorderImage {
                                anchors.fill: parent
                                anchors.rightMargin: panel.u(14)
                                visible: fMa.pressed && !panel.editMode
                                source: theme ? theme.art("n9_event_pressed") : ""
                                border { left: 16; top: 16; right: 16; bottom: 16 }
                            }

                            Rectangle {
                                x: panel.u(2)
                                y: panel.u(8)
                                width: panel.iu(64)
                                height: width
                                radius: panel.u(12)
                                clip: true
                                color: "transparent"

                                Rectangle {
                                    anchors.fill: parent
                                    visible: (fItem.avatarC1 || "").length > 0
                                    radius: parent.radius
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: fItem.avatarC1 || "#334455" }
                                        GradientStop { position: 1.0; color: fItem.avatarC2 || "#1a2430" }
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        text: fItem.avatarInitial || ""
                                        color: "#FFFFFF"
                                        font.family: theme ? theme.fontLight : "sans-serif"
                                        font.pixelSize: Math.round(panel.u(30))
                                    }
                                }

                                Image {
                                    anchors.fill: parent
                                    visible: (fItem.avatarC1 || "").length === 0
                                    source: fItem.iconUrl || (theme ? theme.art("n9_app_rss") : "")
                                    fillMode: Image.PreserveAspectCrop
                                    smooth: true
                                }
                            }

                            Column {
                                id: fTextCol
                                x: panel.u(2 + 64 + 16)
                                y: panel.u(8)
                                width: parent.width - x - panel.u(14)
                                spacing: panel.u(4)

                                Text {
                                    width: parent.width
                                    text: fItem.title || ""
                                    color: "#FFFFFF"
                                    font.family: theme ? theme.fontBold : "sans-serif"
                                    font.bold: true
                                    font.pixelSize: panel.tu(22)
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }

                                Text {
                                    visible: (fItem.body || "").length > 0
                                    width: parent.width
                                    text: fItem.body || ""
                                    color: "#FFFFFF"
                                    font.family: theme ? theme.fontRegular : "sans-serif"
                                    font.pixelSize: panel.tu(22)
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 5
                                    elide: Text.ElideRight
                                }

                                Image {
                                    visible: (fItem.imageUrl || "").length > 0
                                    width: Math.min(parent.width, panel.u(168))
                                    height: visible ? panel.u(120) : 0
                                    source: fItem.imageUrl || ""
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    smooth: true
                                }

                                Text {
                                    width: parent.width
                                    text: N9Math.formatEventTime(fItem.time) + ((fItem.source || "").length > 0 ? ("  \u2022  " + fItem.source) : "")
                                    color: "#808080"
                                    font.family: theme ? theme.fontRegular : "sans-serif"
                                    font.pixelSize: panel.tu(16)
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: fMa
                                anchors.fill: parent
                                onPressAndHold: { haptics.hold(); panel.editMode = true; }
                                onClicked: {
                                    if (panel.editMode) { panel.editMode = false; return; }
                                    if ((fItem.link || "").length > 0) {
                                        haptics.tick();
                                        MeFishApps.openUrl(fItem.link);
                                    }
                                }
                            }
                        }
                    }
                }

                // Authentic Nokia N9 Today/Events view is pure black beneath DateRow when no events/feeds exist (vid_n9_d @ 00:01.000)
                Item {
                    visible: false
                    width: 1
                    height: 1
                }
            }

            Rectangle {
                anchors.fill: parent
                color: "#000000"
                opacity: panel.editMode ? 0.45 : 0.0
                visible: opacity > 0.01
                z: 20
                Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
            }
        }
    }

    BackToTopButton {
        theme: panel.theme
        label: S.t(MeFishConfig.isZh, "back_to_top")
        shown: panel.showBackToTop
        bottomInset: panel.bottomInset
        onClicked: pannable.scrollToTop(true)
    }

    N9EditToolbar {
        id: toolbar
        theme: panel.theme
        shown: panel.editMode
        bottomInset: panel.bottomInset
        inRow: true
        buttons: [
            { label: S.t(MeFishConfig.isZh, "feeds"), action: function() { haptics.tick(); panel.hideToolbar(); panel.openFeeds(); } },
            { label: S.t(MeFishConfig.isZh, "settings"), action: function() { haptics.tick(); panel.hideToolbar(); panel.openSettings(); } }
        ]
    }
}
