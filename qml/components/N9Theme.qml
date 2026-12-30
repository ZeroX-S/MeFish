import QtQuick 2.6
import QtQuick.Window 2.2 as QtWin
import MeFish 1.0

Item {
    id: n9

    property real screenWidth: 1080
    property real screenHeight: 2400

    readonly property real effectiveW: screenWidth > 0 ? screenWidth : (QtWin.Screen.width > 0 ? QtWin.Screen.width : 1080)
    readonly property real effectiveH: screenHeight > effectiveW * 0.5 ? screenHeight : (QtWin.Screen.height > 0 ? QtWin.Screen.height : 2400)

    // Exact N9 480px short-edge proportional mapping (1080px -> s = 2.25)
    readonly property real s: Math.min(effectiveW, effectiveH) / 480.0
    readonly property real textScale: MeFishConfig.textScale

    // Harmattan Blanco palette (constants.ini [Palette])
    readonly property color fg: "#FFFFFF"
    readonly property color fg2: "#C8C8C8"
    readonly property color bg: "#000000"
    readonly property color accent: "#4591FF"
    readonly property color linkBlue: "#1080DD"
    readonly property color notifGreen: "#7FB133"

    // Font sizes in N9 px (constants.ini [Fonts])
    readonly property real fontXLarge: 32
    readonly property real fontLarge: 28
    readonly property real fontDefault: 24
    readonly property real fontSmall: 20
    readonly property real fontXSmall: 18
    readonly property real fontXXSmall: 16
    readonly property real statusBarH: 36

    // Nokia Pure fonts loaded straight from assets/fonts
    FontLoader { id: flLight; source: MeFishConfig.fontUrl("nokia_pure_light.ttf") }
    FontLoader { id: flRegular; source: MeFishConfig.fontUrl("nokia_pure_regular.ttf") }
    FontLoader { id: flBold; source: MeFishConfig.fontUrl("nokia_pure_bold.ttf") }
    FontLoader { id: flTabular; source: MeFishConfig.fontUrl("nokia_pure_t_regular.ttf") }

    readonly property string fontLight: flLight.status === FontLoader.Ready ? flLight.name : "sans-serif"
    readonly property string fontRegular: flRegular.status === FontLoader.Ready ? flRegular.name : "sans-serif"
    readonly property string fontBold: flBold.status === FontLoader.Ready ? flBold.name : "sans-serif"
    readonly property string fontTabular: flTabular.status === FontLoader.Ready ? flTabular.name : fontRegular

    function px(v) { return v * s }
    function ipx(v) { return Math.round(v * s) }
    function tpx(v, scaled) { return Math.max(8, Math.round(v * s * (scaled === false ? 1.0 : textScale))) }
    function art(name) { return MeFishConfig.artUrl(name) }
}
