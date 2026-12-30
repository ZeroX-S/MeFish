import QtQuick 2.6
import MeFish 1.0
import "../components"
import "../components/N9Math.js" as N9Math
import "../components/N9Strings.js" as S

// Nokia N9 SwipeLauncherView (meegotouchhome.css) upgraded for MeFish 2.0:
// 4-col grid, press-down highlight, exact launch origin coordinates for zoom choreography,
// 60Hz edge auto-scroll during multi-page icon dragging, direct drag-out & reorder inside
// open triangular N9 folder drawers, N9Haptics tactile feedback, and bilingual zh_CN/en_US UI.
Item {
    id: panel

    property var theme
    property real bottomInset: 0
    property var badgeCounts: ({})
    property string hiddenAppKey: ""
    property bool editMode: false
    property string openFolderId: ""
    property bool moving: pannable.moving

    signal appLaunched(string key)
    signal appLaunchedFrom(string key, real gx, real gy, real gw, real gh, string label, string iconUrl, string tint, string desktopPath)
    signal searchRequested()
    signal pullDownTriggered()
    signal emptyTapped(real gx, real gy)

    N9Haptics { id: haptics }

    function exitEditMode() {
        closeFolder();
        editMode = false;
    }

    function closeFolder() {
        if (openFolderId !== "") {
            openFolderId = "";
        }
    }

    function scrollToTop(animated) {
        pannable.scrollToTop(animated);
    }

    // Lookup global (panel-relative) icon rect for any app key (for return-zoom if needed)
    function iconRectForKey(key) {
        for (var i = 0; i < gridItems.length; ++i) {
            var it = gridItems[i];
            if (it.type === "app" && it.key === key) {
                var ix = slotX(i) + (iu(bwN9) - iu(iconN9)) * 0.5;
                var iy = mainY(i) + (iu(iconBottomN9) - iu(iconN9)) - pannable.contentY;
                return { x: ix, y: iy, w: iu(iconN9), h: iu(iconN9), found: true };
            }
        }
        return { x: width * 0.5 - iu(40), y: height * 0.5 - iu(40), w: iu(80), h: iu(80), found: false };
    }

    readonly property real panelK: MeFishConfig.appsScale
    readonly property real availN9: Math.max(240, width / Math.max(0.5, (theme ? theme.s : 2.25) * panelK))
    readonly property real iconN9: 80.0 * MeFishConfig.iconScale
    readonly property real iconBottomN9: Math.max(80.0, iconN9)
    readonly property real labelH_N9: 18.0 * MeFishConfig.textScale * 1.35
    readonly property real bwN9: Math.max(112.0, iconN9 + 12.0)
    readonly property real bhN9: Math.max(118.0, iconBottomN9 + 8.0 + labelH_N9 + 4.0)
    readonly property real hsN9: 2.0
    readonly property real vsN9: 30.0
    readonly property real padTN9: 24.0
    readonly property real padBN9: 24.0
    readonly property int cols: Math.max(3, Math.floor((availN9 - 26.0 + hsN9) / (bwN9 + hsN9)))
    readonly property real padLN9: (availN9 - (cols * bwN9 + (cols - 1) * hsN9)) * 0.5

    function u(v) { return (theme ? theme.px(v) : v * 2.25) * panelK }
    function iu(v) { return Math.round(u(v)) }

    readonly property var gridItems: MeFishApps.items
    readonly property int openIdx: {
        if (openFolderId === "") return -1;
        for (var i = 0; i < gridItems.length; ++i) {
            if (gridItems[i].type === "folder" && gridItems[i].folderId === openFolderId) return i;
        }
        return -1;
    }
    readonly property var openFolderObj: openIdx >= 0 ? gridItems[openIdx] : null
    readonly property var openFolderApps: openFolderObj ? openFolderObj.apps : []
    readonly property int openFolderRows: Math.max(1, Math.ceil(openFolderApps.length / cols))

    property real folderP: openIdx >= 0 ? 1.0 : 0.0
    Behavior on folderP {
        NumberAnimation { duration: 250; easing.type: Easing.OutExpo }
    }

    // Auto-scroll viewport smoothly when opening a folder near the bottom so the drawer never clips below screen!
    onOpenIdxChanged: {
        if (openIdx >= 0) {
            folderScrollTimer.restart();
        }
    }
    Timer {
        id: folderScrollTimer
        interval: 40
        repeat: false
        onTriggered: {
            if (panel.openIdx < 0) return;
            var viewH = pannable.height - pannable.bottomInset;
            var needBottom = panel.boxTop + panel.boxFullH + panel.u(panel.fBelowN9 + 18);
            var curBottom = pannable.contentY + viewH;
            if (needBottom > curBottom) {
                pannable.scrollToY(pannable.contentY + (needBottom - curBottom), true);
            } else if (panel.slotY(panel.openIdx) < pannable.contentY + panel.u(12)) {
                pannable.scrollToY(panel.slotY(panel.openIdx) - panel.u(12), true);
            }
        }
    }

    function slotX(i) { return u(padLN9 + (i % cols) * (bwN9 + hsN9)) }
    function slotY(i) { return u(padTN9 + Math.floor(i / cols) * (bhN9 + vsN9)) }

    readonly property real fOffsetN9: 80.0
    readonly property real fArrowWN9: 15.0
    readonly property real fArrowHN9: 10.0
    readonly property real fPadN9: 6.0
    readonly property real fNameHN9: 48.0
    readonly property real fMinPageN9: 118.0
    readonly property real fBelowN9: 24.0

    readonly property real boxTop: openIdx >= 0 ? (slotY(openIdx) + u(fOffsetN9 + fArrowHN9)) : 0
    readonly property real boxPageH: Math.max(u(fMinPageN9), openFolderRows * u(bhN9) + (openFolderRows - 1) * u(vsN9))
    readonly property real boxFullH: u(fPadN9 + fNameHN9) + boxPageH + u(fPadN9 + 16.0)
    readonly property real rowShift: {
        if (openIdx < 0) return 0;
        var nextRowTop = slotY(openIdx) + u(bhN9 + vsN9);
        return Math.max(0, (boxTop + boxFullH + u(fBelowN9)) - nextRowTop);
    }

    function mainY(i) {
        var extra = (openIdx >= 0 && Math.floor(i / cols) > Math.floor(openIdx / cols)) ? (rowShift * folderP) : 0;
        return slotY(i) + extra;
    }

    // Drag-and-drop state (main grid & folder interior)
    property int dragIndex: -1
    property string dragAppKey: ""
    property string dragIconUrl: ""
    property string dragLabel: ""
    property bool dragFromFolder: false
    property int dragFolderIdx: -1
    property real dragX: 0
    property real dragY: 0
    property real dragScreenY: -1
    property int hoverFolderIdx: -1

    // 60Hz auto-scroll timer when dragging an icon near top or bottom edge of the viewport!
    Timer {
        id: dragEdgeScrollTimer
        interval: 16
        repeat: true
        running: (panel.dragIndex >= 0 || panel.dragFromFolder) && panel.dragScreenY >= 0
        onTriggered: {
            var edgeZone = panel.u(85);
            var maxStep = panel.u(14);
            var botLim = panel.height - panel.bottomInset - (panel.editMode ? (theme ? theme.ipx(toolbar.barHeightN9) : 162) : 0);
            var dy = 0;
            if (panel.dragScreenY < edgeZone) {
                dy = -maxStep * (1.0 - Math.max(0, panel.dragScreenY) / edgeZone);
            } else if (panel.dragScreenY > botLim - edgeZone) {
                dy = maxStep * Math.min(1.0, (panel.dragScreenY - (botLim - edgeZone)) / edgeZone);
            }
            if (Math.abs(dy) > 0.5) {
                var before = pannable.contentY;
                pannable.nudge(dy);
                var moved = pannable.contentY - before;
                if (moved !== 0) {
                    panel.dragY += moved;
                }
            }
        }
    }

    function badgeCountForItem(it) {
        if (MeFishConfig.badges === "off" || panel.editMode) return 0;
        if (!badgeCounts) return 0;
        if (it.type === "app") {
            return (badgeCounts[it.desktopId] || badgeCounts[it.key] || 0);
        }
        var sum = 0;
        var arr = it.apps || [];
        for (var j = 0; j < arr.length; ++j) {
            sum += (badgeCounts[arr[j].desktopId] || badgeCounts[arr[j].key] || 0);
        }
        return sum;
    }

    function slotAtPoint(px, py) {
        var best = -1;
        var bestD = 1e9;
        for (var i = 0; i < gridItems.length; ++i) {
            var cx = slotX(i) + u(bwN9) * 0.5;
            var cy = mainY(i) + u(bhN9) * 0.5;
            var dx = px - cx;
            var dy = py - cy;
            var d = Math.sqrt(dx * dx + dy * dy);
            if (d < bestD) { bestD = d; best = i; }
        }
        return best;
    }

    function folderSlotAtPoint(px, py) {
        var best = -1;
        var bestD = 1e9;
        var baseTop = boxTop + u(fPadN9 + fNameHN9);
        for (var i = 0; i < openFolderApps.length; ++i) {
            var cx = slotX(i) + u(bwN9) * 0.5;
            var cy = baseTop + Math.floor(i / cols) * u(bhN9 + vsN9) + u(bhN9) * 0.5;
            var dx = px - cx;
            var dy = py - cy;
            var d = Math.sqrt(dx * dx + dy * dy);
            if (d < bestD) { bestD = d; best = i; }
        }
        return best;
    }

    function emitLaunchWithRect(appObj, iconItem) {
        haptics.tick();
        var pt = iconItem.mapToItem(panel, 0, 0);
        panel.appLaunchedFrom(
            appObj.key,
            pt.x, pt.y, iconItem.width, iconItem.height,
            appObj.label || "",
            appObj.iconUrl || "",
            appObj.tint || "#2c3e50",
            appObj.desktopPath || ""
        );
        panel.appLaunched(appObj.key);
    }

    N9Pannable {
        id: pannable
        anchors.fill: parent
        theme: panel.theme
        interactive: panel.dragIndex < 0 && !panel.dragFromFolder
        bottomInset: panel.bottomInset + (panel.editMode ? (theme ? theme.ipx(toolbar.barHeightN9) : 162) : 0)
        onPullDownTriggered: panel.pullDownTriggered()

        Item {
            id: gridContainer
            width: pannable.width
            readonly property int totalRows: Math.max(1, Math.ceil(panel.gridItems.length / panel.cols))
            readonly property real baseH: panel.u(panel.padTN9 + totalRows * panel.bhN9 + (totalRows - 1) * panel.vsN9 + panel.padBN9)
            readonly property real withFolderH: panel.openIdx >= 0
                ? Math.max(baseH + panel.rowShift * panel.folderP, panel.boxTop + (panel.boxFullH + panel.u(panel.fBelowN9)) * panel.folderP)
                : baseH
            height: Math.max(withFolderH, pannable.height - pannable.bottomInset)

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
                    if (panel.openFolderId !== "") panel.closeFolder();
                    else if (panel.editMode) panel.editMode = false;
                    else {
                        var pt = mapToItem(panel, mouse.x, mouse.y);
                        panel.emptyTapped(pt.x, pt.y);
                    }
                }
            }

            // Main grid items (apps & folders)
            Repeater {
                model: panel.gridItems
                delegate: Item {
                    id: tile
                    readonly property var itemData: modelData
                    readonly property bool isFolder: itemData.type === "folder"
                    readonly property bool isOpenFolder: isFolder && itemData.folderId === panel.openFolderId
                    readonly property bool isDragged: !panel.dragFromFolder && panel.dragIndex === index
                    readonly property bool isFlyingLaunch: !isFolder && panel.hiddenAppKey.length > 0 && itemData.key === panel.hiddenAppKey
                    readonly property int badgeNum: panel.badgeCountForItem(itemData)

                    x: isDragged ? panel.dragX : panel.slotX(index)
                    y: isDragged ? panel.dragY : panel.mainY(index)
                    width: panel.iu(panel.bwN9)
                    height: panel.iu(panel.bhN9)
                    z: isDragged ? 50 : (isOpenFolder ? 12 : 2)
                    // Exact N9 SwipeLauncherButtonStyle: dragged zoom 1.15, OutExpo 250ms reorder!
                    scale: isDragged ? 1.15 : (panel.hoverFolderIdx === index ? 1.18 : (tileMouse.pressed && !panel.editMode ? 0.92 : 1.0))
                    opacity: {
                        if (isFlyingLaunch) return 0.35;
                        if (isDragged) return 0.96;
                        if (tileMouse.pressed && !panel.editMode) return 0.78;
                        if (panel.openIdx >= 0) {
                            if (isOpenFolder) return panel.editMode ? 0.5 : 1.0;
                            return panel.editMode ? 0.25 : 0.5;
                        }
                        return panel.editMode ? 0.5 : 1.0;
                    }

                    Behavior on x { enabled: !tile.isDragged; NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
                    Behavior on y { enabled: !tile.isDragged && (panel.folderP === 0 || panel.folderP === 1); NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
                    Behavior on opacity { enabled: !tile.isFlyingLaunch; NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }
                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutExpo } }

                    Item {
                        id: iconBox
                        width: panel.iu(panel.iconN9)
                        height: width
                        x: (parent.width - width) * 0.5
                        y: panel.iu(panel.iconBottomN9) - height

                        Image {
                            anchors.fill: parent
                            source: tile.isFolder
                                ? (theme ? theme.art((itemData.apps && itemData.apps.length > 0) ? "n9_app_folder" : "n9_app_folder_empty") : "")
                                : itemData.iconUrl
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            asynchronous: true
                        }

                        Grid {
                            visible: tile.isFolder && itemData.apps && itemData.apps.length > 0
                            anchors.centerIn: parent
                            columns: 2
                            spacing: Math.max(2, Math.round(panel.u(5.0 * MeFishConfig.iconScale)))
                            Repeater {
                                model: tile.isFolder ? (itemData.apps || []).slice(0, 4) : []
                                delegate: Image {
                                    width: Math.round(panel.u(26.0 * MeFishConfig.iconScale))
                                    height: width
                                    source: modelData.iconUrl
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    asynchronous: true
                                }
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width - panel.u(4)
                        y: panel.iu(panel.iconBottomN9 + 8.0)
                        text: itemData.label || ""
                        color: "#FFFFFF"
                        font.family: theme ? theme.fontRegular : "sans-serif"
                        font.pixelSize: Math.max(8, Math.round(panel.u(18.0 * MeFishConfig.textScale)))
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    // Notification badge
                    Rectangle {
                        visible: tile.badgeNum > 0 && !panel.editMode
                        readonly property bool isDot: MeFishConfig.badges === "dot"
                        width: isDot ? panel.iu(14) : Math.max(panel.iu(24), badgeLbl.implicitWidth + panel.iu(10))
                        height: isDot ? panel.iu(14) : panel.iu(24)
                        radius: height * 0.5
                        color: "#E53935"
                        border.color: "#000000"
                        border.width: Math.max(1, panel.iu(1.5))
                        x: iconBox.x + iconBox.width - width * 0.72
                        y: iconBox.y - height * 0.28

                        Text {
                            id: badgeLbl
                            visible: !parent.isDot
                            anchors.centerIn: parent
                            text: tile.badgeNum > 99 ? "99+" : String(tile.badgeNum)
                            color: "#FFFFFF"
                            font.family: theme ? theme.fontBold : "sans-serif"
                            font.bold: true
                            font.pixelSize: Math.max(8, Math.round(panel.u(14)))
                        }
                    }

                    // Edit mode X close badge
                    Item {
                        visible: panel.editMode && itemData.removable && (panel.openIdx < 0 || tile.isOpenFolder)
                        width: panel.iu(48)
                        height: width
                        x: iconBox.x + iconBox.width - width * 0.58
                        y: iconBox.y - height * 0.35
                        z: 20

                        Image {
                            anchors.centerIn: parent
                            width: panel.iu(36)
                            height: width
                            source: theme ? theme.art("n9_close_thumbnail") : ""
                            smooth: true
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                haptics.tick();
                                if (tile.isFolder) {
                                    if (panel.openFolderId === itemData.folderId) panel.closeFolder();
                                    MeFishApps.deleteFolder(itemData.folderId);
                                } else {
                                    MeFishApps.uninstallApp(itemData.key);
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        property real startGX: 0
                        property real startGY: 0
                        property real origX: 0
                        property real origY: 0
                        property bool heldTriggered: false

                        Timer {
                            id: holdTimer
                            interval: panel.editMode ? 180 : 500
                            repeat: false
                            onTriggered: {
                                if (!tileMouse.pressed) return;
                                tileMouse.heldTriggered = true;
                                haptics.hold();
                                if (!panel.editMode) panel.editMode = true;
                                if (MeFishConfig.demoMode) return;
                                panel.dragFromFolder = false;
                                panel.dragIndex = index;
                                panel.dragAppKey = tile.isFolder ? "" : itemData.key;
                                panel.dragX = tileMouse.origX;
                                panel.dragY = tileMouse.origY;
                            }
                        }

                        onPressed: {
                            heldTriggered = false;
                            var pt = mapToItem(gridContainer, mouse.x, mouse.y);
                            var spt = mapToItem(panel, mouse.x, mouse.y);
                            startGX = pt.x; startGY = pt.y;
                            origX = tile.x; origY = tile.y;
                            panel.dragScreenY = spt.y;
                            holdTimer.restart();
                        }

                        onPositionChanged: {
                            var pt = mapToItem(gridContainer, mouse.x, mouse.y);
                            var spt = mapToItem(panel, mouse.x, mouse.y);
                            panel.dragScreenY = spt.y;
                            if (holdTimer.running) {
                                if (Math.abs(pt.x - startGX) > panel.u(28) || Math.abs(pt.y - startGY) > panel.u(28)) {
                                    holdTimer.stop();
                                }
                            }
                            if (panel.dragIndex === index && !panel.dragFromFolder) {
                                panel.dragX = origX + (pt.x - startGX);
                                panel.dragY = origY + (pt.y - startGY);
                                var cx = panel.dragX + tile.width * 0.5;
                                var cy = panel.dragY + tile.height * 0.5;
                                var target = panel.slotAtPoint(cx, cy);
                                if (!tile.isFolder && target >= 0 && target !== index && panel.gridItems[target].type === "folder") {
                                    if (panel.hoverFolderIdx !== target) haptics.tick();
                                    panel.hoverFolderIdx = target;
                                } else {
                                    panel.hoverFolderIdx = -1;
                                }
                            }
                        }

                        onReleased: {
                            holdTimer.stop();
                            panel.dragScreenY = -1;
                            if (panel.dragIndex === index && !panel.dragFromFolder) {
                                var cx = panel.dragX + tile.width * 0.5;
                                var cy = panel.dragY + tile.height * 0.5;
                                var target = panel.slotAtPoint(cx, cy);
                                var hov = panel.hoverFolderIdx;
                                panel.dragIndex = -1;
                                panel.hoverFolderIdx = -1;
                                if (!tile.isFolder && hov >= 0 && hov < panel.gridItems.length) {
                                    haptics.tick();
                                    MeFishApps.moveIntoFolder(itemData.key, panel.gridItems[hov].folderId);
                                } else if (target >= 0 && target !== index) {
                                    haptics.tick();
                                    MeFishApps.moveItem(index, target);
                                }
                            }
                        }

                        onCanceled: {
                            holdTimer.stop();
                            panel.dragScreenY = -1;
                            if (panel.dragIndex === index && !panel.dragFromFolder) {
                                panel.dragIndex = -1;
                                panel.hoverFolderIdx = -1;
                            }
                        }

                        onClicked: {
                            if (heldTriggered) { heldTriggered = false; return; }
                            if (panel.editMode) {
                                if (tile.isFolder) {
                                    panel.openFolderId = (panel.openFolderId === itemData.folderId) ? "" : itemData.folderId;
                                } else {
                                    panel.editMode = false;
                                }
                                return;
                            }
                            if (tile.isFolder) {
                                haptics.tick();
                                panel.openFolderId = (panel.openFolderId === itemData.folderId) ? "" : itemData.folderId;
                            } else if (itemData.isSearch) {
                                haptics.tick();
                                panel.searchRequested();
                            } else {
                                panel.emitLaunchWithRect(itemData, iconBox);
                            }
                        }
                    }
                }
            }

            // Floating ghost icon while dragging an app out of or inside an open Folder!
            Item {
                visible: panel.dragFromFolder
                x: panel.dragX
                y: panel.dragY
                width: panel.iu(panel.bwN9)
                height: panel.iu(panel.bhN9)
                scale: 1.12
                opacity: 0.92
                z: 60

                Image {
                    width: panel.iu(panel.iconN9)
                    height: width
                    x: (parent.width - width) * 0.5
                    y: panel.iu(panel.iconBottomN9) - height
                    source: panel.dragIconUrl
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width - panel.u(4)
                    y: panel.iu(panel.iconBottomN9 + 8.0)
                    text: panel.dragLabel
                    color: "#FFFFFF"
                    font.family: theme ? theme.fontRegular : "sans-serif"
                    font.pixelSize: Math.max(8, Math.round(panel.u(18.0 * MeFishConfig.textScale)))
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }

            // Authentic N9 Folder Container Drawer (black box + #505050 border + triangular arrow head)
            Item {
                id: folderDrawer
                visible: panel.folderP > 0.005 && panel.openIdx >= 0
                x: 0
                y: panel.boxTop - panel.u(panel.fArrowHN9)
                width: gridContainer.width
                height: panel.boxFullH * panel.folderP + panel.u(panel.fArrowHN9)
                z: 15

                Canvas {
                    id: drawerCanvas
                    anchors.fill: parent
                    readonly property real arrowX: panel.openIdx >= 0 ? (panel.slotX(panel.openIdx) + panel.u(panel.bwN9 * 0.5)) : width * 0.5
                    readonly property real p: panel.folderP
                    onArrowXChanged: requestPaint()
                    onPChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        if (height < 4) return;
                        var ah = panel.u(panel.fArrowHN9) * Math.min(1.0, p * 2.0);
                        var aw = panel.u(panel.fArrowWN9) * 0.5;
                        var topY = panel.u(panel.fArrowHN9);
                        var botY = height - 1;
                        var ax = arrowX;

                        ctx.beginPath();
                        ctx.moveTo(0, topY);
                        ctx.lineTo(ax - aw, topY);
                        ctx.lineTo(ax, topY - ah);
                        ctx.lineTo(ax + aw, topY);
                        ctx.lineTo(width, topY);
                        ctx.lineTo(width, botY);
                        ctx.lineTo(0, botY);
                        ctx.closePath();
                        ctx.fillStyle = "#000000";
                        ctx.fill();

                        ctx.beginPath();
                        ctx.moveTo(0, topY);
                        ctx.lineTo(ax - aw, topY);
                        ctx.lineTo(ax, topY - ah);
                        ctx.lineTo(ax + aw, topY);
                        ctx.lineTo(width, topY);
                        ctx.lineWidth = Math.max(1, panel.u(1));
                        ctx.strokeStyle = "#505050";
                        ctx.stroke();

                        ctx.beginPath();
                        ctx.moveTo(0, botY);
                        ctx.lineTo(width, botY);
                        ctx.stroke();
                    }
                }

                Item {
                    id: folderInterior
                    x: 0
                    y: panel.u(panel.fArrowHN9)
                    width: parent.width
                    height: Math.max(0, parent.height - panel.u(panel.fArrowHN9))
                    clip: true

                    Item {
                        id: folderHeader
                        x: panel.u(panel.padLN9 + 2)
                        y: panel.u(panel.fPadN9)
                        width: parent.width - 2 * x
                        height: panel.iu(panel.fNameHN9 - 6)

                        Rectangle {
                            anchors.fill: parent
                            visible: panel.editMode
                            radius: panel.u(8)
                            color: "#B3FFFFFF"
                        }

                        TextInput {
                            id: folderNameInput
                            anchors.fill: parent
                            anchors.leftMargin: panel.editMode ? panel.u(12) : 0
                            anchors.rightMargin: panel.u(12)
                            verticalAlignment: Text.AlignVCenter
                            text: panel.openFolderObj ? panel.openFolderObj.label : ""
                            color: panel.editMode ? "#000000" : "#FFFFFF"
                            font.family: theme ? theme.fontRegular : "sans-serif"
                            font.pixelSize: Math.max(10, Math.round(panel.u(24.0 * MeFishConfig.textScale)))
                            readOnly: !panel.editMode
                            onEditingFinished: {
                                if (panel.openFolderId !== "" && text.trim().length > 0) {
                                    MeFishApps.renameFolder(panel.openFolderId, text.trim());
                                }
                            }
                        }
                    }

                    Repeater {
                        model: panel.openFolderApps
                        delegate: Item {
                            id: fTile
                            readonly property var fApp: modelData
                            readonly property bool beingDragged: panel.dragFromFolder && panel.dragFolderIdx === index
                            x: panel.slotX(index)
                            y: panel.u(panel.fPadN9 + panel.fNameHN9) + Math.floor(index / panel.cols) * panel.u(panel.bhN9 + panel.vsN9)
                            width: panel.iu(panel.bwN9)
                            height: panel.iu(panel.bhN9)
                            scale: fMouse.pressed && !panel.editMode ? 0.94 : 1.0
                            opacity: beingDragged ? 0.15 : (panel.folderP * (panel.editMode ? 0.5 : (fMouse.pressed ? 0.72 : 1.0)))

                            Item {
                                id: fIconBox
                                width: panel.iu(panel.iconN9)
                                height: width
                                x: (parent.width - width) * 0.5
                                y: panel.iu(panel.iconBottomN9) - height

                                Image {
                                    anchors.fill: parent
                                    source: fApp.iconUrl
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    asynchronous: true
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width - panel.u(4)
                                y: panel.iu(panel.iconBottomN9 + 8.0)
                                text: fApp.label || ""
                                color: "#FFFFFF"
                                font.family: theme ? theme.fontRegular : "sans-serif"
                                font.pixelSize: Math.max(8, Math.round(panel.u(18.0 * MeFishConfig.textScale)))
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            MouseArea {
                                id: fMouse
                                anchors.fill: parent
                                property real startGX: 0
                                property real startGY: 0
                                property real origGX: 0
                                property real origGY: 0
                                property bool held: false

                                Timer {
                                    id: fHoldTimer
                                    interval: panel.editMode ? 180 : 500
                                    repeat: false
                                    onTriggered: {
                                        if (!fMouse.pressed) return;
                                        fMouse.held = true;
                                        haptics.hold();
                                        if (!panel.editMode) panel.editMode = true;
                                        if (MeFishConfig.demoMode) return;
                                        panel.dragFromFolder = true;
                                        panel.dragFolderIdx = index;
                                        panel.dragAppKey = fApp.key;
                                        panel.dragIconUrl = fApp.iconUrl || "";
                                        panel.dragLabel = fApp.label || "";
                                        panel.dragX = fMouse.origGX;
                                        panel.dragY = fMouse.origGY;
                                    }
                                }

                                onPressed: {
                                    held = false;
                                    var gpt = mapToItem(gridContainer, mouse.x, mouse.y);
                                    var orig = fTile.mapToItem(gridContainer, 0, 0);
                                    var spt = mapToItem(panel, mouse.x, mouse.y);
                                    startGX = gpt.x; startGY = gpt.y;
                                    origGX = orig.x; origGY = orig.y;
                                    panel.dragScreenY = spt.y;
                                    fHoldTimer.restart();
                                }

                                onPositionChanged: {
                                    var gpt = mapToItem(gridContainer, mouse.x, mouse.y);
                                    var spt = mapToItem(panel, mouse.x, mouse.y);
                                    panel.dragScreenY = spt.y;
                                    if (fHoldTimer.running) {
                                        if (Math.abs(gpt.x - startGX) > panel.u(26) || Math.abs(gpt.y - startGY) > panel.u(26)) {
                                            fHoldTimer.stop();
                                        }
                                    }
                                    if (panel.dragFromFolder && panel.dragFolderIdx === index) {
                                        panel.dragX = origGX + (gpt.x - startGX);
                                        panel.dragY = origGY + (gpt.y - startGY);
                                    }
                                }

                                onReleased: {
                                    fHoldTimer.stop();
                                    panel.dragScreenY = -1;
                                    if (panel.dragFromFolder && panel.dragFolderIdx === index) {
                                        var cx = panel.dragX + fTile.width * 0.5;
                                        var cy = panel.dragY + fTile.height * 0.5;
                                        var fid = panel.openFolderId;
                                        var fTop = panel.boxTop;
                                        var fBot = panel.boxTop + panel.boxFullH;
                                        panel.dragFromFolder = false;
                                        panel.dragFolderIdx = -1;
                                        if (cy < fTop - panel.u(16) || cy > fBot + panel.u(16)) {
                                            // Dragged out of the folder drawer onto the main grid!
                                            haptics.tick();
                                            panel.closeFolder();
                                            var mainTarget = panel.slotAtPoint(cx, cy);
                                            MeFishApps.removeFromFolder(fApp.key, fid, mainTarget >= 0 ? mainTarget : -1);
                                        } else {
                                            var fTarget = panel.folderSlotAtPoint(cx, cy);
                                            if (fTarget >= 0 && fTarget !== index) {
                                                haptics.tick();
                                                MeFishApps.reorderInFolder(fid, index, fTarget);
                                            }
                                        }
                                    }
                                }

                                onCanceled: {
                                    fHoldTimer.stop();
                                    panel.dragScreenY = -1;
                                    if (panel.dragFromFolder && panel.dragFolderIdx === index) {
                                        panel.dragFromFolder = false;
                                        panel.dragFolderIdx = -1;
                                    }
                                }

                                onClicked: {
                                    if (held) { held = false; return; }
                                    if (panel.editMode) return;
                                    var iconPt = fIconBox.mapToItem(panel, 0, 0);
                                    var iw = fIconBox.width, ih = fIconBox.height;
                                    panel.closeFolder();
                                    if (fApp.isSearch) {
                                        haptics.tick();
                                        panel.searchRequested();
                                    } else {
                                        haptics.tick();
                                        panel.appLaunchedFrom(
                                            fApp.key, iconPt.x, iconPt.y, iw, ih,
                                            fApp.label || "", fApp.iconUrl || "",
                                            fApp.tint || "#2c3e50", fApp.desktopPath || ""
                                        );
                                        panel.appLaunched(fApp.key);
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: panel.openFolderApps.length === 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: panel.u(panel.fPadN9 + panel.fNameHN9 + 36)
                        text: S.t(MeFishConfig.isZh, "drag_into_folder_hint")
                        color: "#777777"
                        font.family: theme ? theme.fontLight : "sans-serif"
                        font.pixelSize: Math.round(panel.u(18))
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
            { label: S.t(MeFishConfig.isZh, "new_folder"), action: function() {
                haptics.tick();
                var fid = MeFishApps.createFolder(S.t(MeFishConfig.isZh, "folder"));
                if (fid && fid.length > 0) pannable.nudge(1e6);
            }},
            { label: S.t(MeFishConfig.isZh, "done"), action: function() {
                haptics.tick();
                panel.exitEditMode();
            }}
        ]
    }
}
