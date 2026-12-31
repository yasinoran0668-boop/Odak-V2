import QtQuick

Item {
    id: ring
    property real ratio: 0.0
    property int size: 80
    property int strokeWidth: 7
    property color trackColor: Qt.rgba(1, 1, 1, 0.08)
    property color fillColor: "#00E599"
    property color textColor: "#EDEDED"

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    readonly property real clamped: Math.max(0, Math.min(1, Number(ratio) || 0))

    onClampedChanged: canvas.requestPaint()
    onTrackColorChanged: canvas.requestPaint()
    onFillColorChanged: canvas.requestPaint()
    onSizeChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            var cx = width / 2;
            var cy = height / 2;
            var r = Math.max(4, Math.min(width, height) / 2 - ring.strokeWidth);

            // Track circle
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2, false);
            ctx.strokeStyle = ring.trackColor;
            ctx.lineWidth = ring.strokeWidth;
            ctx.stroke();

            // Progress arc
            if (ring.clamped > 0.001) {
                ctx.beginPath();
                ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * ring.clamped, false);
                ctx.strokeStyle = ring.fillColor;
                ctx.lineWidth = ring.strokeWidth;
                ctx.lineCap = "round";
                ctx.stroke();
            }
        }
    }

    Text {
        anchors.centerIn: parent
        text: Math.round(ring.clamped * 100) + "%"
        color: ring.textColor
        font.pixelSize: Math.max(11, Math.round(ring.size * 0.21))
        font.bold: true
        font.family: "monospace"
    }

    Component.onCompleted: canvas.requestPaint()
}
