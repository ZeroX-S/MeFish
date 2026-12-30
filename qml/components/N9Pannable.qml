import QtQuick 2.6
import MeFish 1.0
import "N9Math.js" as N9Math

// Authentic MeeGo Touch vertical kinetic scroller (MPhysics2DPanning::integrateAxis,
// libmeegotouchcore.so.0.25.9 @ 0x43fb6c28) backed by QtQuick Flickable's C++
// childMouseEventFilter so child taps/long-presses and horizontal SwipeHome never fight.
Item {
    id: root

    property var theme
    property alias contentItem: flick.contentItem
    property alias contentHeight: flick.contentHeight
    property alias contentY: flick.contentY
    property alias interactive: flick.interactive
    property real bottomInset: 0
    property real topMarginOffset: 0
    property bool moving: flick.moving || physicsRunning || glideAnim.running
    property bool pullDownEnabled: true

    default property alias contentData: contentHolder.data

    signal scrolled(real pos)
    signal pullDownTriggered()

    readonly property real maxScroll: Math.max(0, contentHolder.height + bottomInset - height)

    // MPhysics2DPanning parameters (mpannablewidgetstyle.css)
    readonly property real slidingFriction: 0.965
    readonly property real borderSpringK: 0.06
    readonly property real borderFriction: 0.66
    readonly property real maxVelocityN9: 150.0
    readonly property real tickMs: 1000.0 / 60.0

    property bool physicsRunning: false
    property real vel: 0.0
    property real physPos: 0.0
    property real prevPos: 0.0
    property real accMs: 0.0
    property double lastTickTime: 0
    property bool startedAtTop: false
    property bool pullFired: false
    property real indicatorAlpha: 0.0

    function scrollToTop(animated) {
        stopPhysics();
        flick.cancelFlick();
        if (!animated || flick.contentY <= 0) {
            flick.contentY = 0;
            physPos = 0;
            scrolled(0);
            return;
        }
        var screens = flick.contentY / Math.max(1, height);
        glideAnim.from = flick.contentY;
        glideAnim.to = 0;
        glideAnim.duration = Math.min(750, Math.round(300 + 120 * Math.sqrt(screens)));
        glideAnim.restart();
    }

    function scrollToY(targetY, animated) {
        stopPhysics();
        flick.cancelFlick();
        var clamped = N9Math.clamp(targetY, 0, maxScroll);
        if (!animated || Math.abs(clamped - flick.contentY) < 1) {
            flick.contentY = clamped;
            physPos = clamped;
            scrolled(clamped);
            return;
        }
        glideAnim.from = flick.contentY;
        glideAnim.to = clamped;
        glideAnim.duration = 250;
        glideAnim.restart();
    }

    function nudge(dy) {
        stopPhysics();
        var next = N9Math.clamp(flick.contentY + dy, 0, maxScroll);
        if (next !== flick.contentY) {
            flick.contentY = next;
            physPos = next;
            showIndicator();
            scrolled(next);
        }
    }

    function stopPhysics() {
        physicsRunning = false;
        vel = 0;
        glideAnim.stop();
    }

    function showIndicator() {
        fadeOutAnim.stop();
        indicatorAlpha = 1.0;
        hideTimer.restart();
    }

    function startPhysics(initialVelPxPerTick) {
        var s = theme ? theme.s : 2.25;
        var cap = maxVelocityN9 * s;
        vel = N9Math.clamp(initialVelPxPerTick, -cap, cap);
        physPos = flick.contentY;
        prevPos = physPos;
        accMs = tickMs;
        lastTickTime = Date.now();
        physicsRunning = true;
        showIndicator();
    }

    function stepN9Physics() {
        var start = 0.0;
        var end = maxScroll;
        if (physPos < start) {
            var v2 = vel + borderSpringK * (start - physPos);
            var f = (vel > 0) ? borderFriction : slidingFriction;
            if (physPos + v2 * f >= start) {
                physPos = start;
                vel = 0;
            } else {
                vel = f * v2;
                physPos += vel;
            }
        } else if (physPos > end) {
            var v2b = vel + borderSpringK * (end - physPos);
            var fb = (vel < 0) ? borderFriction : slidingFriction;
            if (physPos + v2b * fb <= end) {
                physPos = end;
                vel = 0;
            } else {
                vel = fb * v2b;
                physPos += vel;
            }
        } else {
            vel *= slidingFriction;
            physPos += vel;
        }
    }

    NumberAnimation {
        id: glideAnim
        target: flick
        property: "contentY"
        easing.type: Easing.OutQuint
        onRunningChanged: if (!running) hideTimer.restart()
    }

    Timer {
        id: physTimer
        interval: 8 // 120Hz visual interpolation over 60Hz N9 physics ticks
        repeat: true
        running: root.physicsRunning
        onTriggered: {
            var now = Date.now();
            var dt = now - root.lastTickTime;
            if (dt < 0 || dt > 100) dt = 16;
            root.lastTickTime = now;
            root.accMs += dt;
            var steps = 0;
            while (root.accMs >= root.tickMs && steps < 6) {
                root.prevPos = root.physPos;
                root.stepN9Physics();
                root.accMs -= root.tickMs;
                steps++;
            }
            if (steps === 6) root.accMs = 0;
            var frac = N9Math.clamp(root.accMs / root.tickMs, 0.0, 1.0);
            var shown = root.prevPos + (root.physPos - root.prevPos) * frac;
            flick.contentY = shown;
            root.scrolled(shown);
            root.showIndicator();

            var s = theme ? theme.s : 2.25;
            var inRange = (root.physPos >= 0 && root.physPos <= root.maxScroll);
            if (inRange && Math.abs(root.vel) < 0.5 * s) {
                root.physicsRunning = false;
                root.vel = 0;
                flick.contentY = N9Math.clamp(root.physPos, 0, root.maxScroll);
                root.scrolled(flick.contentY);
                hideTimer.restart();
            }
        }
    }

    Timer {
        id: hideTimer
        interval: 1500 // MPositionIndicatorStyle hide-timeout
        onTriggered: {
            if (!root.physicsRunning && !flick.dragging) fadeOutAnim.restart();
        }
    }

    NumberAnimation {
        id: fadeOutAnim
        target: root
        property: "indicatorAlpha"
        to: 0.0
        duration: 250
        easing.type: Easing.OutExpo
    }

    Flickable {
        id: flick
        anchors.fill: parent
        clip: true
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.DragOverBounds
        contentWidth: width
        contentHeight: Math.max(height, contentHolder.height + root.bottomInset)
        pressDelay: 0

        onDraggingVerticallyChanged: {
            if (draggingVertically) {
                root.stopPhysics();
                root.startedAtTop = (contentY <= 2);
                root.pullFired = false;
                root.showIndicator();
            } else {
                // Take over flick/overscroll with exact N9 MPhysics2DPanning 60Hz physics
                var vy = verticalVelocity; // px/sec
                flick.cancelFlick();
                if (contentY < 0 || contentY > root.maxScroll || Math.abs(vy) > 40) {
                    root.startPhysics(vy / 60.0);
                } else {
                    hideTimer.restart();
                }
            }
        }

        onContentYChanged: {
            root.scrolled(contentY);
            if (draggingVertically) {
                root.showIndicator();
                if (root.pullDownEnabled && MeFishConfig.pullDown !== "off" &&
                    root.startedAtTop && !root.pullFired &&
                    contentY < -(theme ? theme.px(95) : 210)) {
                    root.pullFired = true;
                    root.pullDownTriggered();
                }
            }
        }

        Item {
            id: contentHolder
            width: flick.width
            height: childrenRect.height
        }
    }

    // Authentic MPositionIndicatorStyle scrollbar (n9_position_indicator.png, 6 N9 px wide, min 20 N9 px)
    BorderImage {
        id: scrollBar
        visible: MeFishConfig.showScrollbars && root.indicatorAlpha > 0.01 &&
                 (contentHolder.height + root.bottomInset) > root.height
        opacity: root.indicatorAlpha
        source: theme ? theme.art("n9_position_indicator") : ""
        border { left: 0; right: 0; top: 6; bottom: 6 }
        width: theme ? theme.ipx(6) : 13
        x: root.width - (theme ? theme.px(4) : 9) - width
        readonly property real margin: theme ? theme.px(4) : 9
        readonly property real track: Math.max(1, root.height - root.bottomInset - 2 * margin)
        readonly property real total: Math.max(1, contentHolder.height + root.bottomInset)
        readonly property real minH: theme ? theme.px(20) : 45
        readonly property real rawH: Math.max(minH, track * root.height / total)
        height: {
            if (flick.contentY < 0) return Math.max(minH, rawH + flick.contentY);
            if (flick.contentY > root.maxScroll) return Math.max(minH, rawH - (flick.contentY - root.maxScroll));
            return rawH;
        }
        y: {
            if (flick.contentY < 0) return margin;
            if (flick.contentY > root.maxScroll) return margin + track - height;
            return margin + (track - rawH) * (flick.contentY / Math.max(1, root.maxScroll));
        }
    }
}
