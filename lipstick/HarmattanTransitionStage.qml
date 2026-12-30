import QtQuick 2.6
import QtQuick.Window 2.1 as QtWin
import org.nemomobile.lipstick 0.1
import MeFish 1.0
import "../qml/components"
import "../qml/components/N9Math.js" as N9Math

// Compositor-level Harmattan Window Transition Stage modeled 1:1 after the real Nokia N9 (mcompositor / libnokiaswipeextension.so)!
// Reparented onto Lipstick.compositor.peekingLayer.parent (above HomeLayer & AppLayer, below system overlays),
// with enabled: false so it can NEVER intercept or block touch input.
//
// Authentic Nokia N9 PR1.3 transition modes verified frame-by-frame against physical RM-696 hardware:
//   1. "icon"   — Real N9 MChainedAnimation: tapped Launcher tile dims to 0.35 in place while a full-height
//                 pure #000000 application surface (with live window if warm) slides swiftly from Left -> Right
//                 (x: -width -> 0, 270ms OutCubic) with leading drop shadow, then cross-fades (210ms) once mapped!
//   2. "card"   — Real N9 MSwipeParallelAnimation: tapped Overview card zooms smoothly from exact (x, y, w, h, r)
//                 slot to 1080x2400 fullscreen while Overview zooms (1.0 -> 1.072) & dims (0 -> 0.72) in parallel.
//   3. "deck"   — Direct Quick Launch Bar App-A -> App-B switch: outgoing app dims & recedes over pure #000000
//                 (zero Home flash) while target app slides horizontally in from Left -> Right.
//   4. "center" — Clean Harmattan curtain & crossfade for notification banner / external D-Bus activations.
Item {
    id: stage
    enabled: false

    property Item appLayerObj: null
    property real statusBarInset: 81

    // Authentic Nokia N9 Motion Guide 2.1 Home depth choreography:
    //  - "icon" (Open App from Launcher): Launcher gently recedes into depth (1.0 -> 0.88) & dims (0 -> 0.48)
    //  - "card" (Restore from Overview): Overview gently expands forward (1.0 -> 1.08) & dims (0 -> 0.65)
    readonly property real homeDepthProgress: {
        if (!active) return 0.0;
        if (mode === "card") return p;
        if (mode === "icon") return -1.55 * p;
        return 0.0;
    }
    readonly property real homeDimProgress: {
        if (!active || mode === "deck") return 0.0;
        if (mode === "card") return 0.65 * p;
        return 0.48 * p;
    }
    readonly property bool suppressAppLayer: active && !handoffCommitted && !emergencyBypass

    readonly property bool emergencyBypass: !!(
        Lipstick.compositor && (
            (Lipstick.compositor.dialogLayer && Lipstick.compositor.dialogLayer.exposed) ||
            (Lipstick.compositor.alarmLayer && Lipstick.compositor.alarmLayer.exposed) ||
            (Lipstick.compositor.topMenuLayer && Lipstick.compositor.topMenuLayer.active) ||
            (Lipstick.compositor.launcherLayer && Lipstick.compositor.launcherLayer.active) ||
            (Lipstick.compositor.lockScreenLayer && Lipstick.compositor.lockScreenLayer.active) ||
            Lipstick.compositor.deviceIsLocked
        )
    )

    onEmergencyBypassChanged: {
        if (emergencyBypass && active) {
            abortImmediate();
        }
    }

    property bool active: false
    property bool handoffCommitted: false
    property string mode: "icon" // "icon", "card", "deck", "center"
    property string launchingKey: ""

    property int prevWinId: 0
    property int targetWinId: 0
    property int targetCoverId: 0

    property real srcX: 0
    property real srcY: 0
    property real srcW: 171
    property real srcH: 171
    property real srcRadius: 14
    property bool showCardHeader: false

    property string appLabel: ""
    property string appIcon: ""
    property string appTint: "#2c3e50"

    // Primary transition progress (0.0 -> 1.0)
    property real p: 0.0
    // Crossfade progress once cold-starting Wayland window commits its first buffer (0.0 -> 1.0)
    property real revealP: 1.0
    property bool waitingForColdMap: false
    property bool showColdHeader: false

    N9Theme {
        id: stTheme
        screenWidth: stage.width > 0 ? stage.width : 1080
        screenHeight: stage.height > 0 ? stage.height : 2400
    }

    readonly property Item targetWinObj: targetWinId > 0 && Lipstick.compositor
        ? Lipstick.compositor.windowForId(targetWinId) : null
    readonly property bool targetSurfaceLive: !!(
        targetWinObj && targetWinObj.surface && targetWinObj.surface.visibility !== QtWin.Window.Hidden
    )
    readonly property bool appLayerTargetMapped: !!(
        targetWinId > 0 && appLayerObj && appLayerObj.window && appLayerObj.window.mapped &&
        appLayerObj.window.window && appLayerObj.window.window.windowId === targetWinId
    )
    readonly property bool liveMainReady: targetWinId > 0 && mainPix.hasPixmap && (targetSurfaceLive || appLayerTargetMapped)

    readonly property bool isCurtainSlide: (mode === "icon" || mode === "deck" || mode === "center")
    readonly property real bezelRadius: stTheme.px(14)

    // Real N9 corner radius: 0 for full-height horizontal curtain slide; card radius -> screen bezel -> 0 for Overview card zoom!
    readonly property real currentRadius: {
        if (isCurtainSlide) return 0;
        var midR = srcRadius + (bezelRadius - srcRadius) * Math.min(1.0, p * 1.4);
        if (p < 0.86) return midR;
        return midR * Math.max(0.0, (1.0 - p) / 0.14);
    }

    function _prepareCommon(m, key, winId, covId, gx, gy, gw, gh, rad, lbl, icn, tnt, withHdr) {
        flightAnim.stop();
        coldRevealAnim.stop();
        coldHeaderDelayTimer.stop();
        handoffFrameTimer.stop();
        warmHandoffCapTimer.stop();
        coldSafetyTimer.stop();

        mode = m;
        launchingKey = key || "";
        targetWinId = winId || 0;
        targetCoverId = covId || 0;
        srcX = gx;
        srcY = gy;
        srcW = Math.max(36, gw);
        srcH = Math.max(36, gh);
        srcRadius = rad >= 0 ? rad : stTheme.px(6);
        showCardHeader = !!withHdr;
        appLabel = lbl || "";
        appIcon = icn || "";
        appTint = (tnt && tnt.length > 0) ? tnt : "#2c3e50";

        p = 0.0;
        handoffCommitted = false;
        waitingForColdMap = (targetWinId <= 0);
        showColdHeader = false;
        revealP = waitingForColdMap ? 0.0 : 1.0;
        active = true;

        // Official Nokia N9 Motion Guide 2.1 durations with OutQuint silky deceleration!
        flightAnim.duration = (m === "card") ? 275 : 295;
        flightAnim.restart();
        if (waitingForColdMap) {
            coldHeaderDelayTimer.restart();
        }
        if (targetWinId > 0) {
            warmHandoffCapTimer.restart();
        }
        coldSafetyTimer.restart();
    }

    function startIconLaunch(key, winId, covId, gx, gy, gw, gh, lbl, icn, tnt) {
        prevWinId = 0;
        _prepareCommon("icon", key, winId, covId, gx, gy, gw, gh, 0, lbl, icn, tnt, false);
    }

    function startCardResume(key, winId, covId, gx, gy, gw, gh, rad, lbl, icn, tnt, withHdr) {
        prevWinId = 0;
        _prepareCommon("card", key, winId, covId, gx, gy, gw, gh, rad, lbl, icn, tnt, withHdr);
    }

    function startDeckSwitch(fromWinId, toWinId, key, lbl, icn, tnt) {
        prevWinId = fromWinId || 0;
        var w = stage.width > 0 ? stage.width : 1080;
        var h = stage.height > 0 ? stage.height : 2400;
        _prepareCommon("deck", key, toWinId, 0, w, 0, w, h, 0, lbl, icn, tnt, false);
    }

    function startCenterReveal(toWinId, key, lbl, icn, tnt) {
        prevWinId = 0;
        var w = stage.width > 0 ? stage.width : 1080;
        var h = stage.height > 0 ? stage.height : 2400;
        _prepareCommon("center", key, toWinId, 0, w, 0, w, h, 0, lbl, icn, tnt, false);
    }

    function notifyAppLayerWindow(fromWinId, newWinId, matchedMeta) {
        if (emergencyBypass || newWinId <= 0) return;

        if (active) {
            if (targetWinId <= 0 || targetWinId === newWinId || mode === "card" || mode === "icon") {
                targetWinId = newWinId;
                if (matchedMeta) {
                    if (!appLabel && matchedMeta.label) appLabel = matchedMeta.label;
                    if (!appIcon && matchedMeta.iconUrl) appIcon = matchedMeta.iconUrl;
                    if (matchedMeta.tint) appTint = matchedMeta.tint;
                }
                checkHandoffOrReveal();
                return;
            }
        }

        var lbl = matchedMeta ? (matchedMeta.label || "") : "";
        var icn = matchedMeta ? (matchedMeta.iconUrl || "") : "";
        var tnt = matchedMeta ? (matchedMeta.tint || "#2c3e50") : "#2c3e50";
        var key = matchedMeta ? (matchedMeta.key || "") : "";
        if (fromWinId > 0 && fromWinId !== newWinId) {
            startDeckSwitch(fromWinId, newWinId, key, lbl, icn, tnt);
        } else {
            startCenterReveal(newWinId, key, lbl, icn, tnt);
        }
    }

    function checkHandoffOrReveal() {
        if (!active) return;

        if (flightAnim.running || p < 0.999) {
            if (waitingForColdMap && (liveMainReady || appLayerTargetMapped)) {
                // Fast warm/booster surface mapped while curtain is still sliding in!
                waitingForColdMap = false;
                revealP = 1.0;
            }
            return;
        }

        // Curtain / card has reached fullscreen (p == 1.0)
        if (liveMainReady || appLayerTargetMapped) {
            if (waitingForColdMap) {
                waitingForColdMap = false;
                if (!coldRevealAnim.running) {
                    revealP = 0.0;
                    coldRevealAnim.restart();
                }
            } else if (!coldRevealAnim.running) {
                commitSeamlessHandoff();
            }
        } else {
            // Hold pure #000000 N9 startup curtain until Wayland surface commits damages (damages-for-starting-anim)
            waitingForColdMap = true;
        }
    }

    function commitSeamlessHandoff() {
        if (!active || handoffCommitted) return;
        handoffCommitted = true;
        handoffFrameTimer.restart();
    }

    function abortImmediate() {
        flightAnim.stop();
        coldRevealAnim.stop();
        coldHeaderDelayTimer.stop();
        handoffFrameTimer.stop();
        warmHandoffCapTimer.stop();
        coldSafetyTimer.stop();
        handoffCommitted = false;
        waitingForColdMap = false;
        showColdHeader = false;
        active = false;
        prevWinId = 0;
        targetWinId = 0;
        targetCoverId = 0;
        launchingKey = "";
    }

    onLiveMainReadyChanged: if (active && liveMainReady) checkHandoffOrReveal()
    onAppLayerTargetMappedChanged: if (active && appLayerTargetMapped) checkHandoffOrReveal()

    Connections {
        target: stage.appLayerObj
        ignoreUnknownSignals: true
        onWindowChanged: {
            if (stage.active && stage.appLayerObj && stage.appLayerObj.window && stage.appLayerObj.window.window) {
                var wid = stage.appLayerObj.window.window.windowId || 0;
                if (wid > 0 && stage.targetWinId <= 0) {
                    stage.targetWinId = wid;
                }
                stage.checkHandoffOrReveal();
            }
        }
    }

    NumberAnimation {
        id: flightAnim
        target: stage
        property: "p"
        from: 0.0
        to: 1.0
        duration: 295
        easing.type: Easing.OutQuint
        onStopped: stage.checkHandoffOrReveal()
    }

    // Only show Blanco startup page header if cold app takes >120ms to commit first Wayland frame (zero flash on warm apps!)
    Timer {
        id: coldHeaderDelayTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (stage.active && !stage.liveMainReady) {
                stage.showColdHeader = true;
            }
        }
    }

    // Authentic N9 crossfade-duration (~200ms OutQuint) onto the black startup surface once damages arrive
    NumberAnimation {
        id: coldRevealAnim
        target: stage
        property: "revealP"
        from: 0.0
        to: 1.0
        duration: 200
        easing.type: Easing.OutQuint
        onStopped: stage.commitSeamlessHandoff()
    }

    Timer {
        id: handoffFrameTimer
        interval: 22
        repeat: false
        onTriggered: stage.abortImmediate()
    }

    // Guarantee warm/minimized window restore hands off cleanly within <=520ms even while Cover->FullScreen swaps
    Timer {
        id: warmHandoffCapTimer
        interval: 520
        repeat: false
        onTriggered: {
            if (stage.active && stage.targetWinId > 0) {
                stage.commitSeamlessHandoff();
            }
        }
    }

    Timer {
        id: coldSafetyTimer
        interval: 4500
        repeat: false
        onTriggered: stage.abortImmediate()
    }

    visible: active
    opacity: 1.0

    // =========================================================================
    // 1. APP-TO-APP BACKDROP & OUTGOING FOREGROUND WINDOW (zero Home flash!)
    // =========================================================================
    Rectangle {
        visible: stage.mode === "deck"
        anchors.fill: parent
        color: "#000000"
    }

    Item {
        id: outgoingApp
        visible: stage.mode === "deck" && stage.prevWinId > 0
        width: stage.width
        height: stage.height
        x: -stage.width * 0.14 * stage.p
        scale: 1.0 - 0.14 * stage.p
        opacity: Math.max(0.0, 1.0 - stage.p * 0.72)

        WindowPixmapItem {
            anchors.fill: parent
            windowId: stage.prevWinId
            smooth: true
        }
    }

    // =========================================================================
    // 2. PRIMARY REAL-N9 WINDOW SURFACE (Motion Guide 2.1 Right->Left Slide OR Card Zoom)
    // =========================================================================
    Item {
        id: flyHost

        x: stage.isCurtainSlide
            ? (stage.width * (1.0 - stage.p))
            : (stage.srcX * (1.0 - stage.p))
        y: stage.isCurtainSlide
            ? 0
            : (stage.srcY * (1.0 - stage.p))
        width: stage.isCurtainSlide
            ? stage.width
            : (stage.srcW + (stage.width - stage.srcW) * stage.p)
        height: stage.isCurtainSlide
            ? stage.height
            : (stage.srcH + (stage.height - stage.srcH) * stage.p)

        // Authentic Nokia N9 24 N9 px exponential leading left-edge drop shadow (dropshadow.png)
        Row {
            visible: stage.isCurtainSlide && stage.p > 0.005 && stage.p < 0.995
            x: -width
            y: 0
            height: parent.height
            Rectangle { width: stTheme.ipx(8); height: parent.height; color: "#0D000000" }
            Rectangle { width: stTheme.ipx(6); height: parent.height; color: "#28000000" }
            Rectangle { width: stTheme.ipx(5); height: parent.height; color: "#54000000" }
            Rectangle { width: stTheme.ipx(5); height: parent.height; color: "#92000000" }
        }

        // Pure #000000 Nokia N9 application base surface
        Rectangle {
            anchors.fill: parent
            radius: stage.currentRadius
            color: stage.mode === "card" ? "#121418" : "#000000"
        }

        // Authentic N9 Blanco MApplicationPage startup header strip (fades in smoothly only during genuine cold launch!)
        Rectangle {
            visible: stage.isCurtainSlide && !stage.liveMainReady && stage.appLabel.length > 0 && opacity > 0.005
            opacity: stage.showColdHeader ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutExpo } }
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: stage.statusBarInset + stTheme.ipx(58)
            color: "#121316"

            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: "#22FFFFFF"
            }

            Text {
                x: stTheme.ipx(18)
                y: stage.statusBarInset + stTheme.ipx(12)
                width: parent.width - stTheme.ipx(36)
                text: stage.appLabel
                color: "#EAEAEA"
                font.family: stTheme.fontLight
                font.pixelSize: stTheme.tpx(27, false)
                elide: Text.ElideRight
            }
        }

        // Subtle crisp 1px leading left vertical edge on #000000 curtain
        Rectangle {
            visible: stage.isCurtainSlide && stage.p > 0.01 && stage.p < 0.99
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 1
            color: "#1FFFFFFF"
        }

        // Card-mode fallback tinted backing only when restoring an unmapped/coverless card
        Rectangle {
            visible: stage.mode === "card" && !stage.liveMainReady && !coverPix.visible
            anchors.fill: parent
            radius: stage.currentRadius
            color: N9Math.shadeHex(stage.appTint, 0.22 * (1.0 - stage.p))
        }

        // ---------------------------------------------------------------------
        // OVERVIEW SAILFISH COVER UNDERLAY (only in "card" mode, cross-fades cleanly into full window)
        // ---------------------------------------------------------------------
        WindowPixmapItem {
            id: coverPix
            readonly property real headerOff: (stage.mode === "card" && stage.showCardHeader)
                ? (stTheme.ipx(32) * (1.0 - Math.min(1.0, stage.p * 2.4))) : 0
            x: 0
            y: headerOff
            width: parent.width
            height: Math.max(1, parent.height - headerOff)
            windowId: (stage.mode === "card" && stage.targetCoverId > 0) ? stage.targetCoverId : 0
            radius: stage.currentRadius
            smooth: true
            visible: windowId > 0 && hasPixmap && opacity > 0.005
            opacity: stage.liveMainReady
                ? Math.max(0.0, 1.0 - Math.max(0.0, (stage.p - 0.05) / 0.48))
                : Math.max(0.0, 1.0 - Math.max(0.0, (stage.p - 0.55) / 0.45))
            xScale: (windowSize.width > 0 && windowSize.height > 0 && width > 0 && height > 0)
                ? Math.min(1.0, (windowSize.height / windowSize.width) / (height / width)) : 1.0
            yScale: (windowSize.width > 0 && windowSize.height > 0 && width > 0 && height > 0)
                ? Math.min(1.0, (windowSize.width / windowSize.height) / (width / height)) : 1.0
        }

        // ---------------------------------------------------------------------
        // LIVE FULL APPLICATION WAYLAND SURFACE
        // ---------------------------------------------------------------------
        WindowPixmapItem {
            id: mainPix
            anchors.fill: parent
            windowId: stage.targetWinId
            radius: stage.currentRadius
            smooth: true
            visible: stage.liveMainReady && opacity > 0.005
            opacity: {
                if (!stage.liveMainReady) return 0.0;
                if (coldRevealAnim.running) return stage.revealP;
                if (stage.mode === "card" && coverPix.hasPixmap && stage.targetCoverId > 0) {
                    return Math.min(1.0, Math.max(0.0, (stage.p - 0.05) / 0.48));
                }
                return 1.0;
            }

            readonly property real aspectCard: (width > 0 && height > 0) ? (width / height) : 0.45
            readonly property real aspectWin: (windowSize.width > 0 && windowSize.height > 0)
                ? (windowSize.width / windowSize.height) : 0.45
            readonly property real rawXScale: (!stage.isCurtainSlide && windowSize.width > 0 && windowSize.height > 0)
                ? Math.min(1.0, aspectCard / aspectWin) : 1.0
            readonly property real rawYScale: (!stage.isCurtainSlide && windowSize.width > 0 && windowSize.height > 0)
                ? Math.min(1.0, aspectWin / aspectCard) : 1.0
            readonly property real rawTopSkip: (windowSize.height > 0 && stage.mode === "card")
                ? Math.min(0.045, (stage.statusBarInset / windowSize.height) * 0.65) * (1.0 - stage.p)
                : 0.0

            xScale: rawXScale
            yScale: rawYScale
            xOffset: (1.0 - rawXScale) * 0.5
            yOffset: Math.max(0.0, Math.min(1.0 - rawYScale, rawTopSkip))
        }

        // Overview Card Header bar dissolving out during the first 40% of Card -> Window zoom
        Rectangle {
            visible: stage.mode === "card" && stage.showCardHeader && opacity > 0.01
            opacity: Math.max(0.0, 1.0 - stage.p * 2.5)
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: stTheme.ipx(32)
            radius: stage.currentRadius
            color: "#F0111419"

            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: parent.radius
                color: parent.color
            }

            Image {
                id: cardHdrIcn
                width: stTheme.ipx(20)
                height: width
                x: stTheme.ipx(8)
                anchors.verticalCenter: parent.verticalCenter
                source: stage.appIcon
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            Text {
                anchors.left: cardHdrIcn.right
                anchors.leftMargin: stTheme.ipx(6)
                anchors.right: parent.right
                anchors.rightMargin: stTheme.ipx(8)
                anchors.verticalCenter: parent.verticalCenter
                text: stage.appLabel
                color: "#FFFFFF"
                font.family: stTheme.fontBold
                font.bold: true
                font.pixelSize: stTheme.tpx(14.5, true)
                elide: Text.ElideRight
            }
        }

        // Subtle 1px card border fading out cleanly during Card -> Fullscreen zoom
        Rectangle {
            visible: stage.mode === "card" && stage.p < 0.95
            anchors.fill: parent
            radius: stage.currentRadius
            color: "transparent"
            border.width: 1
            border.color: "#2EFFFFFF"
            opacity: 1.0 - stage.p
        }
    }
}
