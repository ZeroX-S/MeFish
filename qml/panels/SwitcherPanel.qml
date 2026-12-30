import QtQuick 2.6
import MeFish 1.0
import "../components"
import "../components/N9Math.js" as N9Math
import "../components/N9Strings.js" as S

// Nokia N9 SwipeSwitcherView (meegotouchhome.css) upgraded for MeFish 2.0 (Hybrid Mode A):
//  - Real N9 live full Wayland window (windowId) -> automatic SFOS Silica Cover (coverId) fallback -> WindowArt fallback
//  - Optional translucent Harmattan card title/icon header + Sailfish CoverActionModel quick action pills
//  - Exact cardRectForWindow() geometry export & hiddenWindowId support for 1:1 edge-swipe fly-in / fly-out
//  - Authentic Nokia N9 two-finger pinch card resizing (2-col Detail <-> 3-col Overview)
//  - Staggered 20ms InBack(2) Close all + bilingual zh_CN/en_US labels & N9Haptics.
Item {
    id: panel

    property var theme
    property real bottomInset: 0
    property bool editMode: false
    property bool lipstickMode: false
    property var liveWindows: []
    property Component liveWindowDelegate: null
    property int hiddenWindowId: 0 // hidden while flying in/out on HarmattanSwipeOverlay
    property bool moving: pannable.moving

    signal activateWindow(int windowId, string appKey)
    signal activateWindowFrom(int windowId, string appKey, real gx, real gy, real gw, real gh, int coverId, string label, string iconUrl, string tint)
    signal closeWindow(int windowId, string appKey)
    signal pullDownTriggered()
    signal emptyTapped(real gx, real gy)

    N9Haptics { id: haptics }

    function exitEditMode() { editMode = false; }

    readonly property var tilesModel: {
        if (MeFishConfig.demoMode) return MeFishApps.recentApps;
        if (lipstickMode) return liveWindows;
        return MeFishApps.recentApps;
    }

    property int userCols: 0
    property int userColsForCount: -1
    readonly property int cols: {
        if (userCols > 0 && userColsForCount === tilesModel.length) return userCols;
        return tilesModel.length <= MeFishConfig.switcherLargeMax ? 2 : 3;
    }

    readonly property real unit: width > 0 ? (width / 480.0) : (theme ? theme.s : 2.25)
    function u(v) { return v * unit }
    function iu(v) { return Math.round(v * unit) }

    readonly property real tileW_N9: cols === 2 ? 216.0 : 138.0
    readonly property real tileH_N9: cols === 2 ? 368.0 : 235.0
    readonly property real spaceN9: cols === 2 ? 20.0 : 19.0
    readonly property real mLN9: 14.0
    readonly property real mTN9: 14.0
    readonly property real mBN9: 14.0

    // Compute exact panel-relative rectangle of a window's Overview card for 1:1 Swipe fly-in!
    function cardRectForWindow(windowId, appKey) {
        var idx = -1;
        for (var i = 0; i < tilesModel.length; ++i) {
            var e = tilesModel[i];
            if ((windowId > 0 && e.windowId === windowId) || (appKey && appKey.length > 0 && e.key === appKey)) {
                idx = i;
                break;
            }
        }
        if (idx < 0) idx = 0; // Newly minimizing MRU window lands at slot 0!
        var c = idx % cols;
        var r = Math.floor(idx / cols);
        var cx = u(mLN9 + c * (tileW_N9 + spaceN9));
        var cy = u(mTN9 + r * (tileH_N9 + spaceN9)) - pannable.contentY;
        return { x: cx, y: cy, w: iu(tileW_N9), h: iu(tileH_N9), radius: u(4) };
    }

    property var closingSet: ({})
    function markClosing(idKey, delayMs, cb) {
        var next = {};
        for (var k in closingSet) next[k] = closingSet[k];
        next[idKey] = { delay: delayMs };
        closingSet = next;
        closeDispatchTimer.schedule(idKey, delayMs + 350, cb);
    }

    function triggerCloseAll() {
        var list = tilesModel;
        if (!list || list.length === 0) { editMode = false; return; }
        haptics.tick();
        for (var i = 0; i < list.length; ++i) {
            (function(entry, idx) {
                var idKey = panel.lipstickMode && !MeFishConfig.demoMode ? ("w:" + entry.windowId) : ("a:" + entry.key);
                markClosing(idKey, 100 + 20 * idx, function() {
                    if (panel.lipstickMode && !MeFishConfig.demoMode) {
                        panel.closeWindow(entry.windowId, entry.key || "");
                    } else {
                        MeFishApps.closeRecent(entry.key);
                    }
                });
            })(list[i], i);
        }
        editMode = false;
    }

    Item {
        id: closeDispatchTimer
        property var queue: []
        function schedule(idKey, totalMs, fn) {
            var q = queue.slice();
            q.push({ key: idKey, at: Date.now() + totalMs, fn: fn });
            queue = q;
            runner.start();
        }
        Timer {
            id: runner
            interval: 30
            repeat: true
            onTriggered: {
                var now = Date.now();
                var rem = [];
                var fired = [];
                for (var i = 0; i < closeDispatchTimer.queue.length; ++i) {
                    var item = closeDispatchTimer.queue[i];
                    if (now >= item.at) fired.push(item);
                    else rem.push(item);
                }
                closeDispatchTimer.queue = rem;
                if (rem.length === 0) runner.stop();
                for (var j = 0; j < fired.length; ++j) {
                    var cs = {};
                    for (var k in panel.closingSet) {
                        if (k !== fired[j].key) cs[k] = panel.closingSet[k];
                    }
                    panel.closingSet = cs;
                    if (fired[j].fn) fired[j].fn();
                }
            }
        }
    }

    // Empty state label (MLabelStyle#SwipeSwitcherEmptyState: Light 62 N9 px, #323232)
    Text {
        visible: panel.tilesModel.length === 0
        opacity: visible ? (MeFishConfig.hasWallpaper ? 0.55 : 1.0) : 0.0
        Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: panel.u(14)
        anchors.rightMargin: panel.u(14)
        y: ((panel.height - panel.bottomInset) * 0.86 - implicitHeight) * 0.5
        text: S.t(MeFishConfig.isZh, "no_open_apps")
        color: MeFishConfig.hasWallpaper ? "#FFFFFF" : "#323232"
        font.family: theme ? theme.fontLight : "sans-serif"
        font.pixelSize: Math.round(panel.u((MeFishConfig.isZh ? 50.0 : 62.0) * MeFishConfig.textScale))
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
    }

    // Authentic Nokia N9 two-finger pinch card resizing (2-col <-> 3-col)
    PinchArea {
        id: switcherPinch
        anchors.fill: parent
        enabled: panel.tilesModel.length > 0
        property real liveScale: 1.0
        onPinchStarted: liveScale = 1.0
        onPinchUpdated: liveScale = N9Math.clamp(pinch.scale, 0.78, 1.28)
        onPinchFinished: {
            var s = liveScale;
            liveScale = 1.0;
            if (s < 0.86 && panel.tilesModel.length > 0) {
                haptics.tick();
                panel.userCols = 3;
                panel.userColsForCount = panel.tilesModel.length;
            } else if (s > 1.14 && panel.tilesModel.length > 0) {
                haptics.tick();
                panel.userCols = 2;
                panel.userColsForCount = panel.tilesModel.length;
            }
        }

        N9Pannable {
            id: pannable
            anchors.fill: parent
            theme: panel.theme
            scale: 1.0 + (switcherPinch.liveScale - 1.0) * 0.55
            Behavior on scale { enabled: !switcherPinch.pinch.active; NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }
            bottomInset: panel.bottomInset + (panel.editMode ? (theme ? theme.ipx(toolbar.barHeightN9) : 162) : 0)
            onPullDownTriggered: panel.pullDownTriggered()

            Item {
                id: gridHost
                width: pannable.width
                readonly property int rows: Math.ceil(panel.tilesModel.length / panel.cols)
                readonly property real gridH: rows === 0 ? 0 : panel.u(panel.mTN9 + rows * panel.tileH_N9 + (rows - 1) * panel.spaceN9 + panel.mBN9)
                height: Math.max(gridH, pannable.height - pannable.bottomInset)

                MouseArea {
                    anchors.fill: parent
                    z: -1
                    onPressAndHold: {
                        if (!panel.editMode) {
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

                Repeater {
                    model: panel.tilesModel
                    delegate: Item {
                        id: tile
                        readonly property var entry: modelData
                        readonly property string idKey: (panel.lipstickMode && !MeFishConfig.demoMode) ? ("w:" + entry.windowId) : ("a:" + entry.key)
                        readonly property bool isClosing: !!panel.closingSet[idKey]
                        readonly property bool isFlyingHidden: panel.hiddenWindowId > 0 && (entry.windowId || 0) === panel.hiddenWindowId
                        readonly property int col: index % panel.cols
                        readonly property int row: Math.floor(index / panel.cols)

                        x: panel.u(panel.mLN9 + col * (panel.tileW_N9 + panel.spaceN9))
                        y: panel.u(panel.mTN9 + row * (panel.tileH_N9 + panel.spaceN9))
                        width: panel.iu(panel.tileW_N9)
                        height: panel.iu(panel.tileH_N9)
                        scale: isClosing ? 0.5 : (tileMa.pressed && !panel.editMode ? 0.97 : 1.0)
                        opacity: isFlyingHidden ? 0.0 : (isClosing ? 0.0 : 1.0)

                        // Authentic Nokia N9 SwipeSwitcherStyle + Recents.qml staggered 20ms ripple reflow (OutQuint 250ms)!
                        readonly property int rippleDelay: Math.min(180, index * 20)
                        Behavior on x {
                            SequentialAnimation {
                                PauseAnimation { duration: tile.rippleDelay }
                                NumberAnimation { duration: 250; easing.type: Easing.OutQuint }
                            }
                        }
                        Behavior on y {
                            SequentialAnimation {
                                PauseAnimation { duration: tile.rippleDelay }
                                NumberAnimation { duration: 250; easing.type: Easing.OutQuint }
                            }
                        }
                        Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                        Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                        Behavior on scale {
                            NumberAnimation {
                                duration: tile.isClosing ? 250 : 160
                                easing.type: tile.isClosing ? Easing.InBack : Easing.OutQuint
                                easing.overshoot: 2.0
                            }
                        }
                        Behavior on opacity {
                            enabled: !tile.isFlyingHidden
                            NumberAnimation { duration: 240; easing.type: Easing.OutExpo }
                        }

                        Rectangle {
                            id: cardBody
                            anchors.fill: parent
                            radius: panel.u(4)
                            clip: true
                            readonly property bool hasLive: !!(liveLoader.item && liveLoader.item.hasLivePixmap)
                            readonly property real cardK: tile.width / panel.u(216.0) * MeFishConfig.switcherScale
                            color: hasLive ? "#14161A" : N9Math.shadeHex(entry.tint || "#2c3e50", 0.35)

                            // Subtle tinted glass backing behind transparent Sailfish Silica covers/windows
                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                visible: cardBody.hasLive
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: N9Math.shadeHex(entry.tint || "#2c3e50", 0.28) }
                                    GradientStop { position: 1.0; color: N9Math.shadeHex(entry.tint || "#2c3e50", 0.09) }
                                }
                            }

                            // WindowArt tinted gradient card (fallback / standalone / demo / pre-surface launch)
                            Rectangle {
                                id: fallbackArt
                                anchors.fill: parent
                                radius: parent.radius
                                visible: !cardBody.hasLive
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: N9Math.shadeHex(entry.tint || "#2c3e50", 0.55 * 1.08) }
                                    GradientStop { position: 1.0; color: N9Math.shadeHex(entry.tint || "#2c3e50", 0.16 * 1.08) }
                                }

                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: panel.u(46) * cardBody.cardK
                                    color: "#33000000"

                                    Image {
                                        id: stripIcon
                                        width: parent.height * 0.62
                                        height: width
                                        x: panel.u(10) * cardBody.cardK
                                        anchors.verticalCenter: parent.verticalCenter
                                        source: entry.iconUrl || ""
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                    }

                                    Text {
                                        anchors.left: stripIcon.right
                                        anchors.leftMargin: panel.u(6) * cardBody.cardK
                                        anchors.right: parent.right
                                        anchors.rightMargin: panel.u(8)
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: entry.label || entry.title || ""
                                        color: "#FFFFFF"
                                        font.family: theme ? theme.fontBold : "sans-serif"
                                        font.bold: true
                                        font.pixelSize: Math.max(8, Math.round(panel.u(17) * Math.max(0.75, cardBody.cardK) * MeFishConfig.textScale))
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }
                                }

                                Column {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: panel.u(14) * cardBody.cardK
                                    spacing: panel.u(10) * cardBody.cardK
                                    width: parent.width - panel.u(16)

                                    Image {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: panel.u(80) * cardBody.cardK
                                        height: width
                                        source: entry.iconUrl || ""
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                    }

                                    Text {
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        text: entry.label || entry.title || ""
                                        color: "#FFFFFF"
                                        font.family: theme ? theme.fontRegular : "sans-serif"
                                        font.pixelSize: Math.max(8, Math.round(panel.u(20) * Math.max(0.75, cardBody.cardK) * MeFishConfig.textScale))
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }
                                }
                            }

                            // Card main tap area (placed BELOW liveLoader's CoverAction buttons so Cover Actions receive taps!)
                            MouseArea {
                                id: tileMa
                                anchors.fill: parent
                                z: 1
                                onPressAndHold: {
                                    if (!panel.editMode) {
                                        haptics.hold();
                                        panel.editMode = true;
                                    }
                                }
                                onClicked: {
                                    if (panel.editMode) { panel.editMode = false; return; }
                                    haptics.tick();
                                    var pt = tile.mapToItem(panel, 0, 0);
                                    if (panel.lipstickMode && !MeFishConfig.demoMode) {
                                        panel.activateWindowFrom(
                                            entry.windowId || 0, entry.key || "",
                                            pt.x, pt.y, tile.width, tile.height,
                                            entry.coverId || 0, entry.label || entry.title || "",
                                            entry.iconUrl || "", entry.tint || "#2c3e50"
                                        );
                                        panel.activateWindow(entry.windowId || 0, entry.key || "");
                                    } else if (!MeFishConfig.demoMode) {
                                        panel.activateWindow(0, entry.key || "");
                                    }
                                }
                            }

                            // Dedicated non-overlapping Harmattan top title+icon header bar on live cards
                            Rectangle {
                                id: liveHdr
                                visible: cardBody.hasLive && MeFishConfig.overviewHeaders
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: Math.round(panel.u(32) * cardBody.cardK)
                                radius: cardBody.radius
                                color: "#F0111419"
                                z: 3

                                // Square off bottom corners of header while keeping rounded top corners
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: parent.radius
                                    color: parent.color
                                }

                                Image {
                                    id: liveHdrIcon
                                    width: Math.round(panel.u(20) * cardBody.cardK)
                                    height: width
                                    x: Math.round(panel.u(8) * cardBody.cardK)
                                    anchors.verticalCenter: parent.verticalCenter
                                    source: entry.iconUrl || ""
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }

                                Text {
                                    anchors.left: liveHdrIcon.right
                                    anchors.leftMargin: Math.round(panel.u(6) * cardBody.cardK)
                                    anchors.right: parent.right
                                    anchors.rightMargin: Math.round(panel.u(8) * cardBody.cardK)
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: entry.label || entry.title || ""
                                    color: "#FFFFFF"
                                    font.family: theme ? theme.fontBold : "sans-serif"
                                    font.bold: true
                                    font.pixelSize: Math.max(8, Math.round(panel.u(14.5) * Math.max(0.75, cardBody.cardK) * MeFishConfig.textScale))
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: 1
                                    color: "#22FFFFFF"
                                }
                            }

                            // Live Wayland surface texture + SFOS Cover fallback + Cover Actions (Choice A!)
                            Loader {
                                id: liveLoader
                                anchors.top: liveHdr.visible ? liveHdr.bottom : parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                z: 2
                                active: panel.lipstickMode && !MeFishConfig.demoMode && MeFishConfig.livePreviews &&
                                        panel.liveWindowDelegate !== null && ((entry.windowId || 0) > 0 || (entry.coverId || 0) > 0)
                                sourceComponent: panel.liveWindowDelegate
                                onLoaded: {
                                    item.windowId = Qt.binding(function() { return entry.windowId || 0; });
                                    item.coverId = Qt.binding(function() { return entry.coverId || 0; });
                                    item.cornerRadius = Qt.binding(function() { return panel.u(4); });
                                    item.overviewMode = Qt.binding(function() { return MeFishConfig.overviewMode; });
                                    item.showActions = Qt.binding(function() { return MeFishConfig.overviewCoverActions && !panel.editMode; });
                                }
                            }

                            // Crisp 1px Harmattan glass hairline around live window cards
                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                color: "transparent"
                                border.width: 1
                                border.color: "#1CFFFFFF"
                                visible: cardBody.hasLive
                                z: 4
                            }

                            // Edit-mode 50% dim (SwipeSwitcherButtonStyle edit-mode-brightness: 0.5, 250ms OutExpo)
                            Rectangle {
                                anchors.fill: parent
                                color: "#000000"
                                opacity: panel.editMode ? 0.42 : 0.0
                                z: 5
                                Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
                            }
                        }

                        // Close badge (SwipeCloseButtonStyle: 360ms OutBack in / 220ms OutExpo out)
                        Item {
                            id: closeBadge
                            readonly property bool badgeShown: panel.editMode && !tile.isClosing
                            visible: scale > 0.02
                            scale: badgeShown ? 1.0 : 0.0
                            opacity: badgeShown ? 1.0 : 0.0
                            Behavior on scale {
                                NumberAnimation {
                                    duration: closeBadge.badgeShown ? 360 : 220
                                    easing.type: closeBadge.badgeShown ? Easing.OutBack : Easing.OutExpo
                                    easing.overshoot: 1.35
                                }
                            }
                            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }
                            width: panel.iu(46)
                            height: width
                            x: tile.width - width * 0.84
                            y: -height * 0.20
                            z: 10

                            Image {
                                anchors.fill: parent
                                source: theme ? theme.art("n9_close_thumbnail") : ""
                                smooth: true
                            }

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -panel.u(12)
                                onClicked: {
                                    haptics.tick();
                                    panel.markClosing(tile.idKey, 100, function() {
                                        if (panel.lipstickMode && !MeFishConfig.demoMode) {
                                            panel.closeWindow(entry.windowId || 0, entry.key || "");
                                        } else {
                                            MeFishApps.closeRecent(entry.key);
                                        }
                                    });
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    N9EditToolbar {
        id: toolbar
        theme: panel.theme
        shown: panel.editMode
        bottomInset: panel.bottomInset
        inRow: true
        buttons: [
            { label: S.t(MeFishConfig.isZh, "done"), action: function() {
                haptics.tick();
                panel.exitEditMode();
            }},
            { label: S.t(MeFishConfig.isZh, "close_all"), action: function() {
                panel.triggerCloseAll();
            }}
        ]
    }
}
