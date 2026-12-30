import QtQuick 2.6

// Authentic Nokia N9 Harmattan Blanco Slider (MSliderStyle):
// Recessed dark groove + Harmattan #1080DD->#4591FF elapsed fill + real 3x HD Blanco n9_slider_handle.png thumb.
Item {
    id: slider

    property var theme
    property real value: 0.5 // 0.0 .. 1.0
    property bool muted: false
    property bool liveDrag: true

    signal moved(real newValue)

    implicitHeight: theme ? theme.ipx(46) : 104
    implicitWidth: theme ? theme.ipx(240) : 540

    readonly property real padX: theme ? theme.ipx(18) : 40
    readonly property real trackW: Math.max(1, width - padX * 2)
    readonly property real clamped: Math.max(0.0, Math.min(1.0, value))

    // Recessed Blanco slider groove
    Rectangle {
        id: groove
        x: slider.padX
        width: slider.trackW
        height: theme ? theme.ipx(9) : 20
        radius: height * 0.5
        anchors.verticalCenter: parent.verticalCenter
        color: "#1B1D21"
        border.width: 1
        border.color: "#2EFFFFFF"

        Rectangle {
            width: Math.round(parent.width * slider.clamped)
            height: parent.height
            radius: parent.radius
            visible: width > 2
            gradient: Gradient {
                GradientStop { position: 0.0; color: slider.muted ? "#6A6D73" : "#3E98FF" }
                GradientStop { position: 1.0; color: slider.muted ? "#4C4E53" : "#1072D6" }
            }
        }
    }

    // Authentic 3x HD Nokia N9 Blanco slider handle (n9_slider_handle / n9_slider_handle_pressed)
    Image {
        id: thumb
        readonly property real sz: theme ? theme.ipx(44) : 99
        width: sz
        height: sz
        x: Math.round(slider.padX + slider.trackW * slider.clamped - sz * 0.5)
        anchors.verticalCenter: parent.verticalCenter
        source: theme ? theme.art(dragArea.pressed ? "n9_slider_handle_pressed" : "n9_slider_handle") : ""
        fillMode: Image.PreserveAspectFit
        smooth: true
    }

    MouseArea {
        id: dragArea
        anchors.fill: parent
        function emitAt(mx) {
            var v = Math.max(0.0, Math.min(1.0, (mx - slider.padX) / slider.trackW));
            if (slider.liveDrag) slider.moved(v);
            return v;
        }
        onPressed: emitAt(mouse.x)
        onPositionChanged: if (pressed) emitAt(mouse.x)
        onReleased: {
            var v = Math.max(0.0, Math.min(1.0, (mouse.x - slider.padX) / slider.trackW));
            slider.moved(v);
        }
    }
}
