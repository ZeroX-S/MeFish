import QtQuick 2.6

// Authentic Nokia N9 Blanco discrete step slider (n9_slider_groove / elapsed / handle).
Item {
    id: sl

    property var theme
    property int steps: 5
    property int currentIndex: 0
    property string leftLabel: ""
    property string rightLabel: ""
    signal moved(int index)
    signal picked(int index)

    implicitHeight: theme ? theme.ipx(56) : 126

    readonly property real padX: theme ? theme.px(24) : 54
    readonly property real trackW: Math.max(1, width - padX * 2)
    readonly property real frac: steps > 1 ? (currentIndex / (steps - 1)) : 0

    Image {
        x: sl.padX
        y: (parent.height - height) / 2
        width: sl.trackW
        height: theme ? theme.ipx(10) : 22
        source: theme ? theme.art("n9_slider_groove") : ""
        fillMode: Image.Stretch
        smooth: true
    }

    Image {
        x: sl.padX
        y: (parent.height - height) / 2
        width: sl.trackW * sl.frac
        height: theme ? theme.ipx(10) : 22
        source: theme ? theme.art("n9_slider_elapsed") : ""
        fillMode: Image.Stretch
        smooth: true
    }

    // Step tick marks
    Repeater {
        model: sl.steps
        Rectangle {
            width: Math.max(2, theme ? theme.px(2) : 4)
            height: theme ? theme.px(6) : 12
            radius: width / 2
            color: index <= sl.currentIndex ? "#4591FF" : "#555555"
            x: sl.padX + (sl.steps > 1 ? sl.trackW * index / (sl.steps - 1) : 0) - width / 2
            y: (sl.height + (theme ? theme.px(16) : 34)) / 2
        }
    }

    Image {
        id: handle
        width: theme ? theme.ipx(38) : 84
        height: width
        x: sl.padX + sl.trackW * sl.frac - width / 2
        y: (parent.height - height) / 2
        source: theme ? theme.art(ma.pressed ? "n9_slider_handle_pressed" : "n9_slider_handle") : ""
        fillMode: Image.PreserveAspectFit
        smooth: true
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        function updateFromX(mx) {
            if (sl.steps <= 1) return;
            var f = (mx - sl.padX) / sl.trackW;
            if (f < 0) f = 0;
            if (f > 1) f = 1;
            var idx = Math.round(f * (sl.steps - 1));
            if (idx !== sl.currentIndex) {
                sl.currentIndex = idx;
                sl.moved(idx);
            }
        }
        onPressed: updateFromX(mouse.x)
        onPositionChanged: if (pressed) updateFromX(mouse.x)
        onReleased: {
            updateFromX(mouse.x);
            sl.picked(sl.currentIndex);
        }
    }
}
