import QtQuick 2.6
import QtQuick.Window 2.2 as QtWin
import org.nemomobile.lipstick 0.1
import com.jolla.lipstick 0.1
import Sailfish.Lipstick 1.0
import MeFish 1.0
import "../qml/components"
import "../qml/components/N9Strings.js" as S
import "../qml/components/N9Math.js" as N9Math

// 1:1 Official Nokia N9 MeeGo 1.2 Harmattan Bottom-Edge Gesture & Quick Launch Bar Engine
// (Calibrated directly against physical RM-696 open_the_quick_launch_bar_en.mp4, QuickLaunchBarStyle & MSwipeGestureExtension):
//  - Mounted directly on the Lipstick compositor root scene (peekingLayer.parent, z: 45) — ZERO LauncherLayer.active
//    binding loops, ZERO Sailfish full-screen launcherInteractiveArea swipe-down steal!
//  - Authentic N9 Bottom-Edge Physics:
//      1. Drag up from bottom bezel inside an app -> foreground app window ITSELF lifts 1:1 upward (y = -liftPx)
//         with 10 N9 px corners + 24 N9 px drop shadow, revealing zooming-up dimmed Harmattan Home underneath!
//      2. Pause / hold finger (~155ms) in bottom comfort zone -> pure #000000 4-icon Quick Launch Bar
//         (Phone | Messages | Camera | Browser) pops smoothly into bottom 118 N9 px while lifted app rests dimmed
//         right above the bar (y = -dockH) with sharp UNBLURRED 60% scrim!
//      3. Stationary finger release keeps Quick Launch Bar latched open (zero accidental icon misfire!);
//         sliding finger onto an icon after latch & releasing launches in a single fluid stroke!
//      4. Latched bar supports direct icon tap, tap-outside-to-dismiss, and 1:1 finger-following downward swipe close!
//      5. Continuous upward flick/swipe without pausing minimizes app seamlessly into Home Overview card slot
//         (or unlocks Lock Screen upward)!
Item {
    id: dockRoot

    property Item bridgeObj: null
    property Item appLayerObj: null
    property Item lockLayerObj: null
    property Item topMenuLayerObj: null
    property bool dockEnabled: true
    property bool swipeEnabled: true

    N9Theme {
        id: qlTheme
        screenWidth: dockRoot.width > 0 ? dockRoot.width : 1080
        screenHeight: dockRoot.height > 0 ? dockRoot.height : 2400
    }
    N9Haptics { id: haptics }

    function u(v) { return qlTheme.px(v) }
    function iu(v) { return qlTheme.ipx(v) }

    readonly property real dockSidePad: Math.max(iu(12), Math.round(MeFishConfig.bottomCornerRadius * 0.32))
    readonly property real dockBottomPad: Math.round(MeFishConfig.bottomCornerRadius * 0.16)
    readonly property real dockH: iu(118) + dockBottomPad
    readonly property real bezelH: iu(16)
    readonly property real cornerR: u(10)

    // Authentic Nokia N9 Quick Launch order: Phone, Messages, Camera, Web Browser
    readonly property var dockApps: [
        { role: "telephony", art: "n9_app_telephony", desktop: "voicecall-ui.desktop", fallbackDesktop: "jolla-contacts.desktop", labelKey: "ql_phone", tint: "#48A622" },
        { role: "conversation", art: "n9_app_conversation", desktop: "jolla-messages.desktop", fallbackDesktop: "", labelKey: "ql_messages", tint: "#166CE0" },
        { role: "camera", art: "n9_app_camera", desktop: "jolla-camera.desktop", fallbackDesktop: "", labelKey: "ql_camera", tint: "#6B7078" },
        { role: "browser", art: "n9_app_browser", desktop: "sailfish-browser.desktop", fallbackDesktop: "", labelKey: "ql_browser", tint: "#1A79C7" }
    ]

    // Gesture & visual state
    property bool bezelDragging: false
    property bool latched: false
    property bool dismissing: false
    property bool cancelingLift: false
    property bool singleStrokeActive: false
    property bool singleStrokeMoved: false
    property bool startedInApp: false
    property bool startedOnLock: false
    property bool liftingApp: false
    property int liftingWinId: 0
    property real liftPx: 0
    property real dragDownPx: 0
    property real latchFingerX: 0
    property real latchFingerY: 0
    property int hoveredIndex: -1

    // Exported to LipstickBridge so AppLayer stays hidden & Home scales up 0.86 -> 1.0 behind lifted app!
    readonly property bool suppressAppLayer: liftingApp && liftingWinId > 0
    readonly property real homeLiftProgress: suppressAppLayer
        ? N9Math.clamp((-appY) / Math.max(1, dockRoot.height * 0.42), 0.0, 1.0)
        : 0.0

    // Target Y for lifted foreground app window (<= 0)
    readonly property real targetAppY: {
        if (!liftingApp) return 0.0;
        if (dismissing || cancelingLift) return 0.0;
        if (latched) return Math.min(0.0, -dockH + dragDownPx);
        if (bezelDragging) return -liftPx;
        return 0.0;
    }

    property real appY: targetAppY
    Behavior on appY {
        enabled: (dockRoot.latched && dockRoot.dragDownPx <= 0.5)
            || dockRoot.dismissing
            || dockRoot.cancelingLift
            || !dockRoot.bezelDragging
        NumberAnimation {
            duration: (dockRoot.dismissing || dockRoot.cancelingLift) ? 185 : 205
            easing.type: Easing.OutQuint
        }
    }

    // Target 0..1 reveal progress of the pure #000000 4-icon Quick Launch Bar
    readonly property real targetRevealP: {
        if (dismissing || cancelingLift || !dockEnabled) return 0.0;
        if (latched) return N9Math.clamp(1.0 - dragDownPx / Math.max(1.0, dockH), 0.0, 1.0);
        // On Harmattan Home (no foreground app/lock to lift), dock glides 1:1 from pixel 1;
        // inside an app or on Lock Screen, the foreground window lifts first and Dock pops in on hold!
        if (bezelDragging && !startedInApp && !startedOnLock) {
            return N9Math.clamp(liftPx / Math.max(1.0, dockH), 0.0, 1.0);
        }
        return 0.0;
    }

    property real revealP: targetRevealP
    Behavior on revealP {
        enabled: (dockRoot.latched && dockRoot.dragDownPx <= 0.5)
            || dockRoot.dismissing
            || dockRoot.cancelingLift
            || !dockRoot.bezelDragging
        NumberAnimation {
            duration: dockRoot.dismissing ? 185 : 195
            easing.type: Easing.OutQuint
        }
    }

    function slotAtScreenPos(sx, sy) {
        if (sy < dockRoot.height - dockRoot.dockH - dockRoot.iu(36)) return -1;
        if (sy > dockRoot.height - dockRoot.iu(6)) return -1;
        var leftM = dockRoot.dockSidePad;
        var rowW = dockRoot.width - 2 * leftM;
        var rel = sx - leftM;
        if (rel < 0 || rel >= rowW) return -1;
        return Math.max(0, Math.min(3, Math.floor((rel / rowW) * 4)));
    }

    function cleanupImmediate() {
        holdLatchTimer.stop();
        finishTimer.stop();
        bezelDragging = false;
        latched = false;
        dismissing = false;
        cancelingLift = false;
        singleStrokeActive = false;
        singleStrokeMoved = false;
        liftingApp = false;
        liftingWinId = 0;
        liftPx = 0;
        dragDownPx = 0;
        hoveredIndex = -1;
        if (appLayerObj && appLayerObj.mefishHoldPeekHidden !== undefined) {
            appLayerObj.mefishHoldPeekHidden = false;
        }
    }

    Timer {
        id: finishTimer
        interval: 190
        repeat: false
        onTriggered: {
            dockRoot.cleanupImmediate();
        }
    }

    function dismissDock(immediate) {
        holdLatchTimer.stop();
        hoveredIndex = -1;
        singleStrokeActive = false;
        singleStrokeMoved = false;
        bezelDragging = false;
        if (immediate) {
            cleanupImmediate();
            return;
        }
        latched = false;
        dismissing = true;
        dragDownPx = 0;
        finishTimer.restart();
    }

    function cancelAppLiftSmooth() {
        holdLatchTimer.stop();
        bezelDragging = false;
        latched = false;
        cancelingLift = true;
        liftPx = 0;
        finishTimer.restart();
    }

    // Hold-to-latch timer: crisp 155ms pause in bottom comfort zone pops Quick Launch Bar open!
    Timer {
        id: holdLatchTimer
        interval: 155
        repeat: false
        onTriggered: {
            if (dockRoot.bezelDragging && !dockRoot.latched && dockRoot.dockEnabled
                    && dockRoot.liftPx >= dockRoot.iu(20)
                    && dockRoot.liftPx <= dockRoot.height * 0.48) {
                dockRoot.engageLatch(true);
            }
        }
    }

    function engageLatch(fromHold) {
        if (!dockEnabled) return;
        finishTimer.stop();
        dismissing = false;
        cancelingLift = false;
        dragDownPx = 0;
        latched = true;
        singleStrokeActive = !!fromHold && bottomCatcher.pressed;
        singleStrokeMoved = false;
        latchFingerX = bottomCatcher.curX;
        latchFingerY = bottomCatcher.curScreenY;
        hoveredIndex = -1;
        haptics.tick();
    }

    function triggerSlot(idx) {
        if (idx < 0 || idx >= dockApps.length) return;
        var slot = dockApps[idx];
        haptics.tick();

        // If user selected the exact app that is already lifted right above the Quick Launch Bar,
        // simply glide the bar down and restore the app smoothly!
        if (liftingApp && liftingWinId > 0 && bridgeObj && bridgeObj.findRunningWindowEntry) {
            var existing = bridgeObj.findRunningWindowEntry(slot.desktop, slot.fallbackDesktop);
            if (existing && existing.windowId === liftingWinId) {
                dismissDock(false);
                return;
            }
        }

        var slotW = iconsRow.width / 4;
        var iconSz = iu(78);
        var gx = iu(12) + idx * slotW + (slotW - iconSz) * 0.5;
        var gy = dockRoot.height - dockRoot.dockH + (dockRoot.dockH - iconSz) * 0.5;
        var icnSrc = MeFishConfig.iconStyle === "n9"
            ? qlTheme.art(slot.art)
            : ("image://mefish-icon/app/" + slot.desktop + "/" + MeFishConfig.iconStyle + "/" + MeFishConfig.iconShape);
        var lbl = S.t(MeFishConfig.isZh, slot.labelKey);

        var wasLocked = !!(lockLayerObj && lockLayerObj.locked);
        cleanupImmediate();
        if (wasLocked && Lipstick.compositor) {
            Lipstick.compositor.unlock();
        }
        if (bridgeObj && bridgeObj.launchFromExternalRect) {
            bridgeObj.launchFromExternalRect(slot.desktop, slot.fallbackDesktop, gx, gy, iconSz, iconSz, lbl, icnSrc, slot.tint);
            return;
        }
        MeFishApps.launchApp(slot.desktop);
    }

    // Auto-clean if TopMenu opens, Dock is disabled, or screen locks
    onDockEnabledChanged: if (!dockEnabled && (latched || bezelDragging)) dismissDock(true)

    Connections {
        target: dockRoot.topMenuLayerObj
        ignoreUnknownSignals: true
        onExposedChanged: {
            if (dockRoot.topMenuLayerObj && dockRoot.topMenuLayerObj.exposed && (dockRoot.latched || dockRoot.liftingApp)) {
                dockRoot.dismissDock(true);
            }
        }
    }

    Connections {
        target: Lipstick.compositor
        ignoreUnknownSignals: true
        onDisplayOff: dockRoot.cleanupImmediate()
    }

    // =========================================================================
    // 1. LIVE LIFTED FOREGROUND APP WINDOW (1:1 Nokia N9 open_the_quick_launch_bar_en.mp4!)
    // =========================================================================
    Rectangle {
        id: liftedAppCard
        visible: dockRoot.liftingApp && dockRoot.liftingWinId > 0
        x: 0
        y: dockRoot.appY
        width: dockRoot.width
        height: dockRoot.height
        radius: dockRoot.cornerR * N9Math.clamp((-dockRoot.appY) / Math.max(1, dockRoot.iu(36)), 0.0, 1.0)
        color: "#121418"
        z: 10

        // Authentic N9 24 N9 px 4-step drop shadow below lifted window bottom edge!
        Column {
            visible: dockRoot.appY < -2
            x: 0
            y: parent.height
            width: parent.width
            Rectangle { width: parent.width; height: dockRoot.iu(5); color: "#92000000" }
            Rectangle { width: parent.width; height: dockRoot.iu(5); color: "#54000000" }
            Rectangle { width: parent.width; height: dockRoot.iu(6); color: "#28000000" }
            Rectangle { width: parent.width; height: dockRoot.iu(8); color: "#0D000000" }
        }

        WindowPixmapItem {
            anchors.fill: parent
            windowId: dockRoot.liftingApp ? dockRoot.liftingWinId : 0
            radius: liftedAppCard.radius
            smooth: true
        }
    }

    // =========================================================================
    // 2. SHARP UNBLURRED 60% DIM SCRIM & MODAL LATCHED CATCHER ABOVE DOCK
    // =========================================================================
    Rectangle {
        id: dimScrim
        x: 0
        y: 0
        width: dockRoot.width
        height: Math.max(0, dockBar.y)
        color: "#99000000"
        opacity: dockRoot.revealP
        visible: opacity > 0.004 || dockRoot.latched
        z: 20

        MouseArea {
            anchors.fill: parent
            enabled: dockRoot.latched && !dockRoot.dismissing && !dockRoot.singleStrokeActive
            property real pressY: 0
            property real lastY: 0
            property double lastMs: 0
            property real downVel: 0
            property bool dragged: false
            onPressed: {
                pressY = mouse.y;
                lastY = mouse.y;
                lastMs = Date.now();
                downVel = 0;
                dragged = false;
            }
            onPositionChanged: {
                var now = Date.now();
                var dt = Math.max(1, now - lastMs);
                downVel = 0.55 * downVel + 0.45 * ((mouse.y - lastY) / dt);
                lastY = mouse.y;
                lastMs = now;
                var dy = mouse.y - pressY;
                if (!dragged && Math.abs(dy) > dockRoot.iu(10)) dragged = true;
                if (dragged) dockRoot.dragDownPx = Math.max(0, dy);
            }
            onReleased: {
                if (!dragged || dockRoot.dragDownPx > dockRoot.iu(22) || downVel > 0.35) {
                    dockRoot.dismissDock(false);
                } else {
                    dockRoot.dragDownPx = 0;
                }
                dragged = false;
            }
            onCanceled: {
                dockRoot.dragDownPx = 0;
                dragged = false;
            }
        }
    }

    // =========================================================================
    // 3. PURE #000000 4-ICON NOKIA N9 QUICK LAUNCH BAR (118 N9 px)
    // =========================================================================
    Item {
        id: dockBar
        x: 0
        y: dockRoot.height - dockRoot.dockH * dockRoot.revealP
        width: dockRoot.width
        height: dockRoot.dockH
        visible: dockRoot.revealP > 0.003 || dockRoot.latched
        z: 30

        Rectangle {
            anchors.fill: parent
            color: "#000000"

            // Subtle top 1px Blanco separator hairline + soft upward shadow
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: "#24FFFFFF"
            }

            Row {
                id: iconsRow
                anchors.fill: parent
                anchors.leftMargin: dockRoot.dockSidePad
                anchors.rightMargin: dockRoot.dockSidePad
                anchors.bottomMargin: dockRoot.dockBottomPad

                Repeater {
                    model: dockRoot.dockApps.length
                    delegate: Item {
                        id: slotItem
                        readonly property var slot: dockRoot.dockApps[index]
                        readonly property bool isHot: dockRoot.hoveredIndex === index
                        width: iconsRow.width / 4
                        height: iconsRow.height

                        Rectangle {
                            anchors.centerIn: parent
                            width: dockRoot.iu(92)
                            height: width
                            radius: dockRoot.u(22)
                            color: "#24FFFFFF"
                            opacity: slotItem.isHot ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: 90 } }
                        }

                        Image {
                            width: dockRoot.iu(78)
                            height: width
                            anchors.centerIn: parent
                            source: MeFishConfig.iconStyle === "n9"
                                ? qlTheme.art(slot.art)
                                : ("image://mefish-icon/app/" + slot.desktop + "/" + MeFishConfig.iconStyle + "/" + MeFishConfig.iconShape)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            opacity: slotItem.isHot ? 0.84 : 1.0
                            scale: slotItem.isHot ? 0.90 : (0.94 + 0.06 * dockRoot.revealP)
                            Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutQuint } }
                            Behavior on opacity { NumberAnimation { duration: 95; easing.type: Easing.OutQuint } }
                        }
                    }
                }
            }

            // Latched tap / horizontal slide across icons / 1:1 swipe-down-to-close handler
            MouseArea {
                anchors.fill: parent
                enabled: dockRoot.latched && !dockRoot.dismissing && !dockRoot.singleStrokeActive
                property real startX: 0
                property real startY: 0
                property real lastY: 0
                property double lastMs: 0
                property real downVel: 0
                property bool draggingDown: false

                function slotAt(mx) {
                    var rel = mx - iconsRow.x;
                    if (rel < 0 || rel >= iconsRow.width) return -1;
                    return Math.max(0, Math.min(3, Math.floor((rel / iconsRow.width) * 4)));
                }

                onPressed: {
                    startX = mouse.x;
                    startY = mouse.y;
                    lastY = mouse.y;
                    lastMs = Date.now();
                    downVel = 0;
                    draggingDown = false;
                    dockRoot.hoveredIndex = slotAt(mouse.x);
                }
                onPositionChanged: {
                    if (!pressed) return;
                    var now = Date.now();
                    var dt = Math.max(1, now - lastMs);
                    downVel = 0.55 * downVel + 0.45 * ((mouse.y - lastY) / dt);
                    lastY = mouse.y;
                    lastMs = now;
                    var dy = mouse.y - startY;
                    var dx = Math.abs(mouse.x - startX);
                    if (!draggingDown && dy > dockRoot.iu(12) && dy > dx * 0.8) {
                        draggingDown = true;
                        dockRoot.hoveredIndex = -1;
                    }
                    if (draggingDown) {
                        dockRoot.dragDownPx = Math.max(0, dy);
                        return;
                    }
                    var idx = (mouse.y >= -dockRoot.iu(24) && mouse.y <= dockBar.height + dockRoot.iu(12))
                        ? slotAt(mouse.x) : -1;
                    if (idx !== dockRoot.hoveredIndex) {
                        dockRoot.hoveredIndex = idx;
                        if (idx >= 0) haptics.tick();
                    }
                }
                onReleased: {
                    if (draggingDown) {
                        if (dockRoot.dragDownPx > dockRoot.iu(22) || downVel > 0.35) {
                            dockRoot.dismissDock(false);
                        } else {
                            dockRoot.dragDownPx = 0;
                        }
                        draggingDown = false;
                        return;
                    }
                    var idx = dockRoot.hoveredIndex;
                    dockRoot.hoveredIndex = -1;
                    if (idx >= 0) {
                        dockRoot.triggerSlot(idx);
                    }
                }
                onCanceled: {
                    dockRoot.hoveredIndex = -1;
                    dockRoot.dragDownPx = 0;
                    draggingDown = false;
                }
            }
        }
    }

    // =========================================================================
    // 4. BOTTOM BEZEL GESTURE INITIATOR (36px bottom glass edge)
    // =========================================================================
    MouseArea {
        id: bottomCatcher
        x: 0
        y: dockRoot.height - dockRoot.bezelH
        width: dockRoot.width
        height: dockRoot.bezelH
        z: 40
        enabled: (dockRoot.dockEnabled || dockRoot.swipeEnabled)
            && !dockRoot.latched
            && !dockRoot.dismissing
            && !(dockRoot.topMenuLayerObj && dockRoot.topMenuLayerObj.exposed)

        property real curX: 0
        property real curScreenY: 0
        property real lastScreenY: 0
        property real holdAnchorY: 0
        property double lastMs: 0
        property real upVel: 0

        onPressed: {
            finishTimer.stop();
            holdLatchTimer.stop();
            dockRoot.dismissing = false;
            dockRoot.cancelingLift = false;
            dockRoot.dragDownPx = 0;
            dockRoot.hoveredIndex = -1;
            dockRoot.singleStrokeActive = false;
            dockRoot.singleStrokeMoved = false;

            var sy = bottomCatcher.y + mouse.y;
            curX = mouse.x;
            curScreenY = sy;
            lastScreenY = sy;
            holdAnchorY = sy;
            lastMs = Date.now();
            upVel = 0;
            dockRoot.liftPx = 0;

            dockRoot.startedOnLock = !!(dockRoot.lockLayerObj && dockRoot.lockLayerObj.locked);
            dockRoot.startedInApp = !dockRoot.startedOnLock
                && !!(dockRoot.appLayerObj && dockRoot.appLayerObj.exposed && dockRoot.appLayerObj.window
                      && Lipstick.compositor && !Lipstick.compositor.homeActive);
            var appW = dockRoot.startedInApp ? dockRoot.appLayerObj.window : null;
            dockRoot.liftingWinId = (appW && appW.window) ? (appW.window.windowId || 0) : 0;
            dockRoot.liftingApp = false;
            dockRoot.bezelDragging = true;
        }

        onPositionChanged: {
            if (!pressed) return;
            var sx = mouse.x;
            var sy = bottomCatcher.y + mouse.y;
            var now = Date.now();
            var dt = Math.max(1, now - lastMs);
            var instVel = (lastScreenY - sy) / dt; // + = moving upward (px/ms)
            upVel = 0.55 * upVel + 0.45 * instVel;
            lastScreenY = sy;
            lastMs = now;
            curX = sx;
            curScreenY = sy;

            var lift = Math.max(0, dockRoot.height - sy);
            dockRoot.liftPx = lift;

            // Already latched during this continuous stroke: track slide onto Quick Launch icons!
            if (dockRoot.latched && dockRoot.singleStrokeActive) {
                if (!dockRoot.singleStrokeMoved) {
                    var md = Math.hypot(sx - dockRoot.latchFingerX, sy - dockRoot.latchFingerY);
                    if (md >= dockRoot.iu(10)) {
                        dockRoot.singleStrokeMoved = true;
                    }
                }
                if (dockRoot.singleStrokeMoved) {
                    var idx = dockRoot.slotAtScreenPos(sx, sy);
                    if (idx !== dockRoot.hoveredIndex) {
                        dockRoot.hoveredIndex = idx;
                        if (idx >= 0) haptics.tick();
                    }
                }
                return;
            }

            // Engage live foreground app window lift once finger moves > 4 N9 px off bottom bezel
            if (dockRoot.startedInApp && dockRoot.liftingWinId > 0 && !dockRoot.liftingApp && lift > dockRoot.iu(4)) {
                dockRoot.liftingApp = true;
                if (dockRoot.appLayerObj && dockRoot.appLayerObj.mefishHoldPeekHidden !== undefined) {
                    dockRoot.appLayerObj.mefishHoldPeekHidden = true;
                }
                if (dockRoot.bridgeObj && dockRoot.bridgeObj.prepareOverviewForBottomLift) {
                    dockRoot.bridgeObj.prepareOverviewForBottomLift(dockRoot.liftingWinId);
                }
            }

            // Hold-to-latch pause detector (MSwipeGestureExtension::quickLaunchBarTimerTimeout)
            if (dockRoot.dockEnabled && lift >= dockRoot.iu(20) && lift <= dockRoot.height * 0.48) {
                if (Math.abs(sy - holdAnchorY) > dockRoot.iu(8)) {
                    holdAnchorY = sy;
                    holdLatchTimer.restart();
                } else if (!holdLatchTimer.running) {
                    holdLatchTimer.restart();
                }
            } else {
                holdLatchTimer.stop();
            }
        }

        onReleased: {
            holdLatchTimer.stop();
            dockRoot.bezelDragging = false;

            // Case 1: Quick Launch Bar already latched during hold!
            if (dockRoot.latched) {
                var wasMoved = dockRoot.singleStrokeMoved;
                var chosen = dockRoot.hoveredIndex;
                dockRoot.singleStrokeActive = false;
                dockRoot.singleStrokeMoved = false;
                dockRoot.hoveredIndex = -1;
                if (wasMoved && chosen >= 0) {
                    dockRoot.triggerSlot(chosen);
                } else if (wasMoved && curScreenY > dockRoot.height - dockRoot.iu(8)) {
                    dockRoot.dismissDock(false);
                }
                // Stationary release -> Quick Launch Bar stays cleanly latched open!
                return;
            }

            // Case 2: Continuous swipe/flick released before hold timer fired!
            var lift = dockRoot.liftPx;

            // 2a. Inside foreground app -> fast/medium upward swipe minimizes to Home Overview!
            if (dockRoot.startedInApp && dockRoot.liftingWinId > 0) {
                if (dockRoot.swipeEnabled && (lift >= dockRoot.iu(76) || (lift >= dockRoot.iu(30) && upVel > 0.45))) {
                    var wid = dockRoot.liftingWinId;
                    var curLift = Math.max(lift, -dockRoot.appY);
                    haptics.tick();
                    if (dockRoot.bridgeObj && dockRoot.bridgeObj.triggerBottomMinimize) {
                        dockRoot.bridgeObj.triggerBottomMinimize(wid, curLift);
                    }
                    // Note: triggerBottomMinimize keeps appLayer.mefishHoldPeekHidden = true until landAnim completes!
                    dockRoot.liftingApp = false;
                    dockRoot.liftingWinId = 0;
                    dockRoot.liftPx = 0;
                    return;
                }
                // Tiny aborted bottom touch -> smoothly settle app back down to y = 0
                if (dockRoot.liftingApp) {
                    dockRoot.cancelAppLiftSmooth();
                } else {
                    dockRoot.cleanupImmediate();
                }
                return;
            }

            // 2b. On Lock Screen -> fast upward swipe unlocks!
            if (dockRoot.startedOnLock) {
                dockRoot.liftPx = 0;
                if (lift >= dockRoot.iu(72) || (lift >= dockRoot.iu(28) && upVel > 0.45)) {
                    haptics.tick();
                    if (Lipstick.compositor) Lipstick.compositor.unlock();
                }
                return;
            }

            // 2c. On Harmattan Home -> pulling up from bottom bezel latches Quick Launch Bar open!
            if (dockRoot.dockEnabled && (lift >= dockRoot.dockH * 0.40 || (lift >= dockRoot.iu(22) && upVel > 0.32))) {
                dockRoot.engageLatch(false);
            } else {
                dockRoot.liftPx = 0;
            }
        }

        onCanceled: {
            holdLatchTimer.stop();
            dockRoot.bezelDragging = false;
            if (!dockRoot.latched) {
                if (dockRoot.liftingApp) dockRoot.cancelAppLiftSmooth();
                else dockRoot.cleanupImmediate();
            }
        }
    }
}
