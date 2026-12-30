import QtQuick 2.6
import QtGraphicalEffects 1.0
import MeFish 1.0

// Wallpaper behind Home: sharp on Today, GPU FastBlur towards Applications/Overview,
// endless mirrored parallax (0.25 screen width per view), Today dark top shade fading as Today scrolls,
// and 600ms cross-fade to Now Playing artist/album art.
Item {
    id: wall

    property real blurAmount: 0.0   // 0 = Today (sharp), 1 = Applications/Overview
    property real phase: 0.0        // parallax phase in screen widths
    property real topH: 260         // end of Today date row
    property real todayScroll: 0.0  // how far Today is scrolled
    property bool active: true

    readonly property string userWallUrl: MeFishConfig.hasWallpaper
        ? ("file://" + MeFishConfig.wallpaperPath + "?t=" + MeFishConfig.wallpaperStamp)
        : ""
    readonly property string effectiveUrl: (MeFishConfig.wallpaperNowPlaying && MeFishSystem.nowPlayingWallUrl.length > 0)
        ? MeFishSystem.nowPlayingWallUrl
        : userWallUrl
    readonly property bool shown: active && effectiveUrl.length > 0

    visible: shown
    clip: true

    // Track continuous ring travel across wrap-around (exact Wallpaper.kt::ring)
    property real _lastRing: NaN
    property real _travelled: 0.0

    function followRing(offset, n) {
        if (isNaN(_lastRing)) _lastRing = offset;
        var d = offset - _lastRing;
        d = ((d + n / 2.0) % n + n) % n - n / 2.0;
        _lastRing = offset;
        _travelled += d;
        phase = _travelled * 0.25;
    }

    Item {
        id: sourceLayer
        anchors.fill: parent
        visible: !blurEffect.visible

        // Endless mirrored parallax strip: 3 tiles covering any phase seamlessly
        readonly property real shiftPx: MeFishConfig.wallpaperParallax ? (wall.phase * wall.width) : 0
        readonly property real tileW: Math.max(wall.width, wall.height * 0.72)
        readonly property int baseTile: Math.floor((shiftPx) / tileW)
        readonly property real localOffset: -(shiftPx - baseTile * tileW)

        Repeater {
            model: [-1, 0, 1, 2]
            delegate: Image {
                readonly property int tileIdx: sourceLayer.baseTile + modelData
                x: sourceLayer.localOffset + modelData * sourceLayer.tileW
                y: 0
                width: sourceLayer.tileW + 2
                height: wall.height
                source: wall.effectiveUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                smooth: true
                transform: Scale {
                    origin.x: width * 0.5
                    xScale: (((tileIdx % 2) + 2) % 2 === 1) ? -1 : 1
                }
            }
        }
    }

    FastBlur {
        id: blurEffect
        anchors.fill: parent
        source: sourceLayer
        radius: Math.round(MeFishConfig.wallpaperBlur * 72 * wall.blurAmount)
        visible: wall.shown && radius >= 2
        transparentBorder: false
    }

    // Dimness over picture
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: MeFishConfig.wallpaperDim
    }

    // Dark top gradient behind Today's date & weather, fading out as Today scrolls or leaves
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: wall.topH * 1.8
        readonly property real t: 1.0 - wall.blurAmount
        readonly property real scrolled: 1.0 - Math.max(0.0, Math.min(1.0, wall.todayScroll / Math.max(1.0, wall.topH)))
        opacity: MeFishConfig.wallpaperTopShade ? (t * t * scrolled) : 0.0
        visible: opacity > 0.005
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#F2000000" }
            GradientStop { position: 0.55; color: "#E0000000" }
            GradientStop { position: 1.0; color: "#00000000" }
        }
    }
}
