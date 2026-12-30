import QtQuick 2.6

// Exact procedural port of Project-AmiiGo's Pill.kt:
// Normal: dark gradient #2C2C2C->#171717, light top rim, 1px inner top highlight.
// Pressed: Harmattan blue gradient #234765->#083F6C, inner shadow, light bottom rim, #797979 text.
// Disabled: 40% normal button, #797979 text.
Item {
    id: pill

    property var theme
    property string text: ""
    property bool enabled: true
    property bool accent: false
    property bool pressed: mouseArea.pressed && mouseArea.containsMouse && enabled
    property real fontSizeN9: 22
    property real reactiveTopN9: 5
    property real reactiveBottomN9: 5
    property real reactiveSideN9: 12
    signal clicked()

    implicitWidth: Math.max(theme ? theme.px(200) : 450, lbl.implicitWidth + (theme ? theme.px(48) : 108))
    implicitHeight: theme ? theme.ipx(44) : 99

    onPressedChanged: bgCanvas.requestPaint()
    onEnabledChanged: bgCanvas.requestPaint()
    onAccentChanged: bgCanvas.requestPaint()
    onWidthChanged: bgCanvas.requestPaint()
    onHeightChanged: bgCanvas.requestPaint()

    Canvas {
        id: bgCanvas
        anchors.fill: parent
        antialiasing: true

        function roundRectPath(ctx, x, y, w, h, r) {
            var rad = Math.min(r, w / 2, h / 2);
            ctx.beginPath();
            ctx.moveTo(x + rad, y);
            ctx.lineTo(x + w - rad, y);
            ctx.quadraticCurveTo(x + w, y, x + w, y + rad);
            ctx.lineTo(x + w, y + h - rad);
            ctx.quadraticCurveTo(x + w, y + h, x + w - rad, y + h);
            ctx.lineTo(x + rad, y + h);
            ctx.quadraticCurveTo(x, y + h, x, y + h - rad);
            ctx.lineTo(x, y + rad);
            ctx.quadraticCurveTo(x, y, x + rad, y);
            ctx.closePath();
        }

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            if (width <= 2 || height <= 2) return;
            var u = theme ? theme.px(1) : 2.25;
            var a = pill.enabled ? 1.0 : 0.4;
            ctx.save();
            ctx.globalAlpha = a;

            var rx = u, ry = 2 * u, rw = width - 2 * u, rh = height - 3 * u;
            var rad = Math.min(theme ? theme.px(7.5) : 16, rh / 2);
            var ox = rx - u, oy = ry - u, ow = rw + 2 * u, oh = rh + 2 * u;

            if (!pill.pressed) {
                var rimG = ctx.createLinearGradient(0, oy, 0, oy + oh);
                rimG.addColorStop(0.0, "rgba(255,255,255,0.31)");
                rimG.addColorStop(0.35, "rgba(255,255,255,0.09)");
                rimG.addColorStop(1.0, "rgba(255,255,255,0.04)");
                roundRectPath(ctx, ox, oy, ow, oh, rad + u);
                ctx.fillStyle = rimG;
                ctx.fill();

                var bodyG = ctx.createLinearGradient(0, ry, 0, ry + rh);
                if (pill.accent) {
                    bodyG.addColorStop(0.0, "#3582EE");
                    bodyG.addColorStop(1.0, "#1756B3");
                } else {
                    bodyG.addColorStop(0.0, "#2C2C2C");
                    bodyG.addColorStop(1.0, "#171717");
                }
                roundRectPath(ctx, rx, ry, rw, rh, rad);
                ctx.fillStyle = bodyG;
                ctx.fill();

                var edgeG = ctx.createLinearGradient(0, ry, 0, ry + rad);
                edgeG.addColorStop(0.0, pill.accent ? "#68A8FF" : "#3B3B3B");
                edgeG.addColorStop(1.0, "rgba(44,44,44,0)");
                roundRectPath(ctx, rx + u / 2, ry + u / 2, rw - u, rh - u, rad - u / 2);
                ctx.lineWidth = u;
                ctx.strokeStyle = edgeG;
                ctx.stroke();
            } else {
                var pRim = ctx.createLinearGradient(0, oy, 0, oy + oh);
                pRim.addColorStop(0.0, "rgba(0,0,0,0.08)");
                pRim.addColorStop(0.5, "rgba(0,0,0,0.0)");
                pRim.addColorStop(1.0, "rgba(191,191,191,0.43)");
                roundRectPath(ctx, ox, oy, ow, oh, rad + u);
                ctx.fillStyle = pRim;
                ctx.fill();

                var pBody = ctx.createLinearGradient(0, ry, 0, ry + rh);
                pBody.addColorStop(0.0, "#234765");
                pBody.addColorStop(0.12, "#1C5586");
                pBody.addColorStop(0.5, "#0D4F85");
                pBody.addColorStop(0.85, "#0A4D84");
                pBody.addColorStop(1.0, "#083F6C");
                roundRectPath(ctx, rx, ry, rw, rh, rad);
                ctx.fillStyle = pBody;
                ctx.fill();

                roundRectPath(ctx, rx + u / 2, ry + u / 2, rw - u, rh - u, rad - u / 2);
                ctx.lineWidth = u;
                ctx.strokeStyle = "rgba(10,49,86,0.55)";
                ctx.stroke();
            }
            ctx.restore();
        }
    }

    Text {
        id: lbl
        anchors.centerIn: parent
        text: pill.text
        font.family: theme ? theme.fontBold : "sans-serif"
        font.bold: true
        font.pixelSize: theme ? theme.tpx(pill.fontSizeN9, false) : 44
        color: (!pill.enabled || pill.pressed) ? "#797979" : "#FFFFFF"
        elide: Text.ElideRight
        maximumLineCount: 1
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        anchors.topMargin: -(theme ? theme.px(pill.reactiveTopN9) : 10)
        anchors.bottomMargin: -(theme ? theme.px(pill.reactiveBottomN9) : 10)
        anchors.leftMargin: -(theme ? theme.px(pill.reactiveSideN9) : 20)
        anchors.rightMargin: -(theme ? theme.px(pill.reactiveSideN9) : 20)
        enabled: pill.enabled
        onClicked: pill.clicked()
    }
}
