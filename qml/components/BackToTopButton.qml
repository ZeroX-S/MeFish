import QtQuick 2.6

// Floating "Back to top" / "Done" N9 Pill over dark gradient (PanelKit.kt::BackToTopButton).
Item {
    id: btt

    property var theme
    property string label: "Back to top"
    property bool shown: false
    property real bottomInset: 0
    signal clicked()

    width: parent ? parent.width : 0
    height: (theme ? theme.ipx(130) : 292) + bottomInset
    visible: shownF > 0.005
    opacity: shownF

    property real shownF: shown ? 1.0 : 0.0
    Behavior on shownF {
        NumberAnimation { duration: 250; easing.type: Easing.OutExpo }
    }

    y: (parent ? parent.height : 0) - height + (1.0 - shownF) * (theme ? theme.px(80) : 180)

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#00000000" }
            GradientStop { position: 0.4; color: "#D9000000" }
            GradientStop { position: 0.75; color: "#F5000000" }
            GradientStop { position: 1.0; color: "#FF000000" }
        }
    }

    // Strip absorbs touches around the pill
    MouseArea {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: pillBtn.height + btt.bottomInset + (theme ? theme.px(36) : 80)
        enabled: btt.shownF > 0.5
        onClicked: {}
    }

    N9Pill {
        id: pillBtn
        theme: btt.theme
        text: btt.label
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: btt.bottomInset + (theme ? theme.ipx(18) : 40)
        height: theme ? theme.ipx(44) : 99
        onClicked: btt.clicked()
    }
}
