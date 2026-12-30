import QtQuick 2.6
import "N9Math.js" as N9Math

// Authentic Harmattan 3-view circular ring:
// Launcher (0) <-> Overview/Switcher (1) <-> Today/Events (2) <-> Launcher (0)
// Backed by a horizontal Flickable (3-screen virtual runway centered on page 1) so QtQuick
// cleanly arbitrates horizontal ring swipes against vertical N9Pannable scrolls.
Item {
    id: ring

    property var theme
    property bool pagingEnabled: true
    readonly property real effectiveGap: theme ? theme.ipx(14) : 32

    // Continuous ring offset (mod 3): 0 = Launcher, 1 = Switcher, 2 = Events
    property real offset: 0.0
    readonly property int current: ((Math.round(offset) % 3) + 3) % 3

    property Item page0: null
    property Item page1: null
    property Item page2: null

    signal pageSettled(int page)
    signal offsetUpdated(real offset)

    function norm(o) {
        var r = o % 3.0;
        if (r < 0) r += 3.0;
        return r;
    }

    function positionPages() {
        var pages = [page0, page1, page2];
        var w = ring.width;
        if (w <= 0) return;
        for (var i = 0; i < 3; ++i) {
            var p = pages[i];
            if (!p) continue;
            var d = (i - offset) % 3.0;
            if (d < -1.5) d += 3.0;
            if (d >= 1.5) d -= 3.0;
            p.x = d * (w + ring.effectiveGap);
            p.y = 0;
            p.width = w;
            p.height = ring.height;
            p.visible = Math.abs(d) < 1.05;
        }
        offsetUpdated(offset);
    }

    function snapTo(page, animated) {
        settleAnim.stop();
        var cur = offset;
        var target = page;
        while (target - cur > 1.5) target -= 3.0;
        while (cur - target > 1.5) target += 3.0;
        animateTo(target, animated);
    }

    function stepBy(dir) {
        var next = ((current + dir) % 3 + 3) % 3;
        snapTo(next, true);
    }

    function animateTo(target, animated, customDuration) {
        settleAnim.stop();
        if (!animated || width <= 0) {
            offset = norm(target);
            recenterFlick();
            positionPages();
            pageSettled(current);
            return;
        }
        var dist = Math.abs(target - offset);
        settleAnim.duration = customDuration > 0
            ? customDuration
            : Math.round(Math.max(260, Math.min(400, 260 + dist * 140)));
        settleAnim.from = offset;
        settleAnim.to = target;
        settleAnim.restart();
    }

    function recenterFlick() {
        ignoreFlick = true;
        hflick.contentX = width;
        dragStartOffset = offset;
        ignoreFlick = false;
    }

    property bool ignoreFlick: false
    property real dragStartOffset: 0.0
    property double dragStartMs: 0
    property real dragStartX: 0

    onWidthChanged: { recenterFlick(); positionPages(); }
    onHeightChanged: positionPages()
    onOffsetChanged: positionPages()

    // Official Nokia N9 Motion Guide 2.1 : Home : Paging (panDuration ~300-400ms OutQuint!)
    NumberAnimation {
        id: settleAnim
        target: ring
        property: "offset"
        duration: 360
        easing.type: Easing.OutQuint
        onStopped: {
            if (!hflick.draggingHorizontally) {
                ring.offset = ring.norm(ring.offset);
                ring.recenterFlick();
                ring.positionPages();
                ring.pageSettled(ring.current);
            }
        }
    }

    Flickable {
        id: hflick
        anchors.fill: parent
        interactive: ring.pagingEnabled
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width * 3
        contentHeight: height
        contentX: width
        pressDelay: 0
        clip: false

        onDraggingHorizontallyChanged: {
            if (draggingHorizontally) {
                settleAnim.stop();
                ring.offset = ring.norm(ring.offset);
                // Re-center virtual 3-screen runway cleanly so consecutive rapid flicks never hit bounds!
                ring.ignoreFlick = true;
                hflick.contentX = ring.width;
                ring.ignoreFlick = false;
                ring.dragStartOffset = ring.offset;
                ring.dragStartMs = Date.now();
                ring.dragStartX = hflick.contentX;
            } else {
                var vx = horizontalVelocity; // px/sec (>0 means scrolling right -> next page)
                var dx = contentX - ring.dragStartX;
                var dt = Math.max(1, Date.now() - ring.dragStartMs);
                hflick.cancelFlick();

                // Official Nokia N9 Motion Guide 2.1 (Main.qml):
                //  - MSwipeRecognizerStyle flick: >= 5mm within 300ms OR brisk horizontal velocity
                //  - cancelShortEdgePan: 0.27 (27% page width commits page switch effortlessly with one thumb!)
                var swipeDist = theme ? theme.px(48) : 108;
                var isFlick = (dt <= 300 && Math.abs(dx) >= swipeDist) || Math.abs(vx) > swipeDist / 0.28;
                var dragPages = ring.width > 0 ? (dx / ring.width) : 0;
                var target;
                if (isFlick) {
                    if (vx > 0 || (vx === 0 && dx > 0)) target = Math.ceil(ring.offset - 0.001);
                    else target = Math.floor(ring.offset + 0.001);
                } else if (Math.abs(dragPages) >= 0.27) {
                    target = dragPages > 0 ? Math.ceil(ring.dragStartOffset + 0.001) : Math.floor(ring.dragStartOffset - 0.001);
                } else {
                    target = Math.round(ring.offset);
                }
                var speedBonus = Math.min(100, Math.abs(vx) / Math.max(1, ring.width) * 42);
                var dur = Math.round(Math.max(260, Math.min(400, 390 - speedBonus)));
                ring.animateTo(target, true, dur);
            }
        }

        onContentXChanged: {
            if (ring.ignoreFlick || !draggingHorizontally || ring.width <= 0) return;
            ring.offset = ring.dragStartOffset + (contentX - ring.dragStartX) / ring.width;
        }

        Item {
            id: pageHost
            x: hflick.contentX
            y: 0
            width: ring.width
            height: ring.height
        }
    }

    onPage0Changed: { if (page0) { page0.parent = pageHost; positionPages(); } }
    onPage1Changed: { if (page1) { page1.parent = pageHost; positionPages(); } }
    onPage2Changed: { if (page2) { page2.parent = pageHost; positionPages(); } }
}
