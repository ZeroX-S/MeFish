import QtQuick 2.6

// Authentic Nokia N9 Blanco switch (n9_switch_off/on + n9_switch_thumb).
Item {
    id: sw

    property var theme
    property bool checked: false
    signal toggled(bool value)

    implicitWidth: theme ? theme.ipx(66) : 148
    implicitHeight: theme ? theme.ipx(42) : 94

    Image {
        anchors.fill: parent
        source: theme ? theme.art(sw.checked ? "n9_switch_on" : "n9_switch_off") : ""
        fillMode: Image.Stretch
        smooth: true
    }

    Image {
        id: thumb
        width: parent.height
        height: parent.height
        x: sw.checked ? (parent.width - width) : 0
        source: theme ? theme.art(ma.pressed ? "n9_switch_thumb_pressed" : "n9_switch_thumb") : ""
        fillMode: Image.PreserveAspectFit
        smooth: true

        Behavior on x {
            NumberAnimation { duration: 180; easing.type: Easing.OutExpo }
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        anchors.margins: -(theme ? theme.px(8) : 16)
        onClicked: {
            sw.checked = !sw.checked;
            sw.toggled(sw.checked);
        }
    }
}
