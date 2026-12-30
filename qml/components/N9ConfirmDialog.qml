import QtQuick 2.6
import MeFish 1.0
import "N9Strings.js" as S

// Authentic Harmattan MQueryDialog / MDialog modal confirmation overlay
Item {
    id: dlg

    property var theme
    property bool isOpen: false
    property string titleText: ""
    property string bodyText: ""
    property string acceptText: "OK"
    property string cancelText: "Cancel"
    property var acceptCallback: null

    function ask(title, body, okLabel, cancelLabel, onAccept) {
        titleText = title || "";
        bodyText = body || "";
        acceptText = okLabel || S.t(MeFishConfig.isZh, "done");
        cancelText = cancelLabel || S.t(MeFishConfig.isZh, "cancel");
        acceptCallback = onAccept || null;
        isOpen = true;
    }

    function close() {
        isOpen = false;
        acceptCallback = null;
    }

    property real animP: isOpen ? 1.0 : 0.0
    Behavior on animP { NumberAnimation { duration: 200; easing.type: Easing.OutExpo } }

    visible: animP > 0.005
    opacity: animP
    z: 95

    Rectangle {
        anchors.fill: parent
        color: "#BF000000"
        MouseArea {
            anchors.fill: parent
            onClicked: dlg.close()
        }
    }

    Rectangle {
        width: Math.min(parent.width - (theme ? theme.ipx(48) : 108), theme ? theme.ipx(420) : 945)
        height: boxCol.implicitHeight + (theme ? theme.ipx(48) : 108)
        anchors.centerIn: parent
        scale: 0.92 + 0.08 * dlg.animP
        radius: theme ? theme.px(12) : 27
        color: "#1B1D21"
        border.width: Math.max(1, theme ? theme.px(1) : 2)
        border.color: "#44FFFFFF"

        MouseArea { anchors.fill: parent; onClicked: {} }

        Column {
            id: boxCol
            x: theme ? theme.ipx(24) : 54
            y: theme ? theme.ipx(24) : 54
            width: parent.width - 2 * x
            spacing: theme ? theme.ipx(18) : 40

            Text {
                visible: dlg.titleText.length > 0
                width: parent.width
                text: dlg.titleText
                color: "#FFFFFF"
                font.family: theme ? theme.fontBold : "sans-serif"
                font.bold: true
                font.pixelSize: theme ? theme.tpx(26, false) : 58
                wrapMode: Text.WordWrap
            }

            Text {
                visible: dlg.bodyText.length > 0
                width: parent.width
                text: dlg.bodyText
                color: "#D0D0D0"
                font.family: theme ? theme.fontLight : "sans-serif"
                font.pixelSize: theme ? theme.tpx(22, false) : 50
                wrapMode: Text.WordWrap
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: theme ? theme.ipx(14) : 32

                N9Pill {
                    theme: dlg.theme
                    text: dlg.cancelText
                    width: (boxCol.width - (theme ? theme.ipx(14) : 32)) * 0.5
                    height: theme ? theme.ipx(46) : 104
                    onClicked: dlg.close()
                }

                N9Pill {
                    theme: dlg.theme
                    text: dlg.acceptText
                    accent: true
                    width: (boxCol.width - (theme ? theme.ipx(14) : 32)) * 0.5
                    height: theme ? theme.ipx(46) : 104
                    onClicked: {
                        var cb = dlg.acceptCallback;
                        dlg.close();
                        if (cb) cb();
                    }
                }
            }
        }
    }
}
