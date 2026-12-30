import QtQuick 2.6

// MNavigationBarStyleInverted edit-mode bottom toolbar:
// slides in/out from bottom, 250ms outExpo, 1px #333333 hairline, #F2000000 bg.
Item {
    id: bar

    property var theme
    property bool shown: false
    property real bottomInset: 0
    property bool inRow: true
    // List of { label: "...", action: function(){} }
    property var buttons: []

    readonly property real padN9: 14
    readonly property real pillHN9: 44
    readonly property real gapN9: 12
    readonly property int rowCount: inRow ? 1 : Math.max(1, buttons.length)
    readonly property real barHeightN9: padN9 * 2 + rowCount * pillHN9 + (rowCount - 1) * gapN9

    width: parent ? parent.width : 0
    height: (theme ? theme.ipx(barHeightN9) : 162) + bottomInset
    visible: shownF > 0.005

    property real shownF: shown ? 1.0 : 0.0
    Behavior on shownF {
        NumberAnimation { duration: 250; easing.type: Easing.OutExpo }
    }

    y: (parent ? parent.height : 0) - height + (1.0 - shownF) * height

    // Swallow touches behind toolbar
    MouseArea {
        anchors.fill: parent
        enabled: bar.shownF > 0.5
        onClicked: {}
    }

    Rectangle {
        anchors.fill: parent
        color: "#F2000000"
    }

    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: Math.max(1, theme ? theme.px(1) : 2)
        color: "#333333"
    }

    Row {
        visible: bar.inRow
        anchors.horizontalCenter: parent.horizontalCenter
        y: theme ? theme.ipx(bar.padN9) : 32
        spacing: theme ? theme.ipx(bar.gapN9) : 26

        Repeater {
            model: bar.inRow ? bar.buttons.length : 0
            delegate: N9Pill {
                theme: bar.theme
                text: (index < bar.buttons.length && bar.buttons[index]) ? bar.buttons[index].label : ""
                height: theme ? theme.ipx(bar.pillHN9) : 99
                width: {
                    var n = Math.max(1, bar.buttons.length);
                    var maxW = (bar.width - (theme ? theme.px(bar.padN9 * 2 + bar.gapN9 * (n - 1)) : 80)) / n;
                    return Math.min(Math.max(theme ? theme.px(190) : 420, implicitWidth), maxW);
                }
                onClicked: {
                    if (index < bar.buttons.length && bar.buttons[index] && bar.buttons[index].action) {
                        bar.buttons[index].action();
                    }
                }
            }
        }
    }

    Column {
        visible: !bar.inRow
        anchors.horizontalCenter: parent.horizontalCenter
        y: theme ? theme.ipx(bar.padN9) : 32
        spacing: theme ? theme.ipx(bar.gapN9) : 26

        Repeater {
            model: !bar.inRow ? bar.buttons.length : 0
            delegate: N9Pill {
                theme: bar.theme
                text: (index < bar.buttons.length && bar.buttons[index]) ? bar.buttons[index].label : ""
                height: theme ? theme.ipx(bar.pillHN9) : 99
                width: Math.max(theme ? theme.px(220) : 480, implicitWidth)
                onClicked: {
                    if (index < bar.buttons.length && bar.buttons[index] && bar.buttons[index].action) {
                        bar.buttons[index].action();
                    }
                }
            }
        }
    }
}
