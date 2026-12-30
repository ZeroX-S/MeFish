import QtQuick 2.6
import MeFish 1.0
import "../qml/components"
import "../qml/components/N9Strings.js" as S

// 1:1 Official Nokia N9 Harmattan Top Volume Strip (volume.css & n9_ref_topmenu_vol.mp4 @ 00:01.643..00:03.786)!
// Mounted inside /usr/share/lipstick-jolla-home-qt5/volumecontrol/VolumeControl.qml (volumeArea):
//  - Exact N9 ProfileVolumeBar proportions: 17.5% 无声 | 17.5% 蜂鸣 | 65% 响铃-as-slider filled in #4591FF over #323232 track!
//  - When controlling media/call: also displays thin #CC09BA N9 magenta bottom progress strip!
//  - Automatically suppressed whenever HarmattanTopMenu is open so zero overlap ever occurs!
Rectangle {
    id: volHud

    property Item hostWindow: null
    property Item hostRect: null
    property QtObject hostProfile: null
    property QtObject hostVolumeControl: null

    anchors.fill: parent
    color: "#000000"

    N9Theme {
        id: theme
        screenWidth: volHud.width > 0 ? volHud.width : 1080
        screenHeight: 2400
    }
    N9Haptics { id: haptics }

    function iu(v) { return theme.ipx(v) }
    function tu(v) { return theme.tpx(v, false) }

    readonly property bool isMedia: !!(hostWindow && hostWindow.controllingMedia)
    readonly property real mediaFrac: hostRect ? Math.max(0.0, Math.min(1.0, hostRect.displayVolume)) : 0.5
    readonly property string curProf: hostProfile ? (hostProfile.profile || "general") : "general"
    readonly property bool isSilent: curProf === "silent"
    readonly property bool isBeep: curProf === "ambience"
    readonly property bool isRing: !isSilent && !isBeep
    readonly property real ringFrac: isRing
        ? Math.max(0.08, Math.min(1.0, (hostProfile ? hostProfile.ringerVolume : 70) / 100.0))
        : 0.0
    readonly property real mediaStripH: isMedia ? Math.max(6, iu(8)) : 0
    readonly property real cutTop: MeFishConfig.cutoutSafeTop
    readonly property bool portraitCutoutBand: (cutTop > 0 && (parent ? parent.height : 0) >= cutTop + iu(20))
    readonly property real topSafe: portraitCutoutBand ? cutTop : 0
    readonly property real landscapeCutPad: (!portraitCutoutBand && cutTop > 0) ? (cutTop + iu(6)) : 0
    readonly property real cornerTextPad: Math.max(iu(8), Math.round(MeFishConfig.cornerRadius * 0.35), landscapeCutPad)

    // Exact N9 ProfileVolumeBar row: 17.5% 无声 | 17.5% 蜂鸣 | 65% 响铃-as-slider (#4591FF fill!)
    Row {
        id: segRow
        x: 0
        y: volHud.topSafe
        width: parent ? parent.width : 1080
        height: Math.max(volHud.iu(28), (parent ? parent.height : 0) - volHud.topSafe - volHud.mediaStripH - (volHud.isMedia ? 2 : 0))
        spacing: Math.max(2, volHud.iu(3))

        readonly property real narrowW: Math.round(width * 0.175)
        readonly property real ringW: Math.max(10, width - 2 * narrowW - 2 * spacing)

        // 无声
        Rectangle {
            width: segRow.narrowW
            height: segRow.height
            color: volHud.isSilent ? "#4591FF" : (vSilMa.pressed ? "#45484F" : "#323232")
            Text {
                anchors.left: parent.left
                anchors.leftMargin: volHud.cornerTextPad
                anchors.right: parent.right
                anchors.rightMargin: volHud.iu(4)
                anchors.verticalCenter: parent.verticalCenter
                text: MeFishConfig.isZh ? "无声" : "Silent"
                color: volHud.isSilent ? "#FFFFFF" : "#BDBFC4"
                font.family: volHud.isSilent ? theme.fontBold : theme.fontRegular
                font.bold: volHud.isSilent
                font.pixelSize: volHud.tu(16)
                elide: Text.ElideRight
            }
            MouseArea {
                id: vSilMa
                anchors.fill: parent
                onClicked: { haptics.tick(); if (volHud.hostProfile) volHud.hostProfile.profile = "silent"; }
            }
        }

        // 蜂鸣
        Rectangle {
            width: segRow.narrowW
            height: segRow.height
            color: volHud.isBeep ? "#4591FF" : (vBeepMa.pressed ? "#45484F" : "#323232")
            Text {
                anchors.left: parent.left
                anchors.leftMargin: volHud.iu(8)
                anchors.right: parent.right
                anchors.rightMargin: volHud.iu(4)
                anchors.verticalCenter: parent.verticalCenter
                text: MeFishConfig.isZh ? "蜂鸣" : "Beep"
                color: volHud.isBeep ? "#FFFFFF" : "#BDBFC4"
                font.family: volHud.isBeep ? theme.fontBold : theme.fontRegular
                font.bold: volHud.isBeep
                font.pixelSize: volHud.tu(16)
                elide: Text.ElideRight
            }
            MouseArea {
                id: vBeepMa
                anchors.fill: parent
                onClicked: { haptics.tick(); if (volHud.hostProfile) volHud.hostProfile.profile = "ambience"; }
            }
        }

        // 响铃 (proportional #4591FF blue slider bar inside the segment — exact physical N9!)
        Rectangle {
            width: segRow.ringW
            height: segRow.height
            color: "#323232"

            Rectangle {
                width: Math.round(parent.width * volHud.ringFrac)
                height: parent.height
                color: "#4591FF"
                Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutExpo } }
            }

            Text {
                anchors.left: parent.left
                anchors.leftMargin: volHud.iu(10)
                anchors.verticalCenter: parent.verticalCenter
                text: MeFishConfig.isZh ? "响铃" : "Ringing"
                color: volHud.isRing ? "#FFFFFF" : "#BDBFC4"
                font.family: volHud.isRing ? theme.fontBold : theme.fontRegular
                font.bold: volHud.isRing
                font.pixelSize: volHud.tu(16)
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    haptics.tick();
                    if (volHud.hostProfile) volHud.hostProfile.profile = "general";
                }
            }
        }
    }

    // Thin N9 magenta media volume bar along bottom edge when media/call audio is active
    Rectangle {
        visible: volHud.isMedia
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: volHud.mediaStripH
        color: "#323232"

        Rectangle {
            width: Math.round(parent.width * volHud.mediaFrac)
            height: parent.height
            color: "#CC09BA"
            Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutExpo } }
        }
    }
}
