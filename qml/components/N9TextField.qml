import QtQuick 2.6

// 100% Vector Hardware-Antialiased Nokia N9 Harmattan Blanco Text Field (MTextEditStyle):
// Eliminates bitmap 9-patch corner slicing artifacts (polygonal kinks) on high-DPI 1080x2400 screens.
Item {
    id: root

    property var theme
    property alias text: input.text
    property alias inputItem: input
    property string placeholderText: ""
    property string rightIconSource: ""
    property bool showClearButton: true
    property real fontSizeN9: 23

    signal accepted()
    signal escapePressed()
    signal rightIconClicked()

    function forceActiveFocus() { input.forceActiveFocus(); }
    function clearFocus() { input.focus = false; }

    readonly property bool focused: input.activeFocus
    implicitHeight: theme ? theme.ipx(50) : 112
    implicitWidth: theme ? theme.ipx(260) : 585

    // Outer subtle Blanco bevel highlight on light headers
    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 1
        radius: Math.round(height * 0.24)
        color: "transparent"
        border.width: 1
        border.color: "#55FFFFFF"
    }

    // Main recessed white input capsule with crisp Harmattan #1080DD focus ring
    Rectangle {
        id: box
        anchors.fill: parent
        radius: Math.round(height * 0.24)
        color: "#FFFFFF"
        border.width: root.focused ? Math.max(2, Math.round(theme ? theme.px(1.8) : 4)) : Math.max(1, Math.round(theme ? theme.px(1.1) : 2))
        border.color: root.focused ? "#1080DD" : "#9FA4AC"
        antialiasing: true

        // Subtle inner top recess shadow (authentic MeeGo Touch Blanco recessed field feel)
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: box.border.width
            height: Math.max(4, Math.round(parent.height * 0.16))
            radius: Math.max(2, box.radius - box.border.width)
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#1A000000" }
                GradientStop { position: 1.0; color: "#00000000" }
            }
        }

        TextInput {
            id: input
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: trailingRow.left
            anchors.leftMargin: theme ? theme.ipx(14) : 32
            anchors.rightMargin: theme ? theme.ipx(8) : 18
            verticalAlignment: Text.AlignVCenter
            color: "#1E1F22"
            selectionColor: "#A1BFFF"
            selectedTextColor: "#000000"
            font.family: theme ? theme.fontLight : "sans-serif"
            font.pixelSize: theme ? theme.tpx(root.fontSizeN9, false) : 52
            clip: true
            onAccepted: root.accepted()
            Keys.onEscapePressed: root.escapePressed()

            Text {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: input.text.length === 0
                text: root.placeholderText
                color: "#969A9F"
                font.family: input.font.family
                font.pixelSize: input.font.pixelSize
                elide: Text.ElideRight
            }
        }

        Row {
            id: trailingRow
            anchors.right: parent.right
            anchors.rightMargin: theme ? theme.ipx(10) : 22
            anchors.verticalCenter: parent.verticalCenter
            spacing: theme ? theme.ipx(6) : 14

            // Harmattan circular clear '×' button when text is entered
            Rectangle {
                visible: root.showClearButton && input.text.length > 0
                width: theme ? theme.ipx(24) : 54
                height: width
                radius: width * 0.5
                anchors.verticalCenter: parent.verticalCenter
                color: clearMa.pressed ? "#1080DD" : "#C4C8CE"

                Text {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -1
                    text: "\u00D7"
                    color: "#FFFFFF"
                    font.family: theme ? theme.fontBold : "sans-serif"
                    font.bold: true
                    font.pixelSize: Math.round(parent.width * 0.72)
                }

                MouseArea {
                    id: clearMa
                    anchors.fill: parent
                    anchors.margins: -8
                    onClicked: {
                        input.text = "";
                        input.forceActiveFocus();
                    }
                }
            }

            Image {
                visible: root.rightIconSource.length > 0 && (!root.showClearButton || input.text.length === 0)
                width: theme ? theme.ipx(26) : 58
                height: width
                anchors.verticalCenter: parent.verticalCenter
                source: root.rightIconSource
                fillMode: Image.PreserveAspectFit
                smooth: true

                MouseArea {
                    anchors.fill: parent
                    enabled: parent.visible
                    onClicked: root.rightIconClicked()
                }
            }
        }
    }
}
