import QtQuick

// A number over the last two minutes, drawn as water that rises and falls.
Rectangle {
    id: curve

    property string name: ""
    property string value: ""
    property var points: []
    // What fills the height; without it the highest point does.
    property real most: 0

    height: 108
    radius: Theme.horizon ? 20 : 14
    color: Theme.dip
    clip: true
    Accessible.role: Accessible.StaticText
    Accessible.name: `${name}: ${value}`
    onPointsChanged: drawing.requestPaint()

    Canvas {
        id: drawing

        anchors.fill: parent
        onPaint: {
            const pen = getContext("2d");
            pen.clearRect(0, 0, width, height);
            const all = curve.points;
            if (all.length < 2)
                return;
            const top = curve.most || Math.max(1, ...all);
            const at = i => [width - (all.length - 1 - i) * width / 59, height - Math.min(1, all[i] / top) * (height - 52) - 2];
            pen.beginPath();
            pen.moveTo(...at(0));
            for (let i = 1; i < all.length; i++) {
                const a = at(i - 1), b = at(i), middle = (a[0] + b[0]) / 2;
                pen.bezierCurveTo(middle, a[1], middle, b[1], b[0], b[1]);
            }
            pen.strokeStyle = Theme.accent;
            pen.lineWidth = 2;
            pen.stroke();
            pen.lineTo(width, height);
            pen.lineTo(at(0)[0], height);
            pen.closePath();
            pen.globalAlpha = 0.25;
            pen.fillStyle = Theme.accent;
            pen.fill();
        }
    }

    Words {
        x: 14
        y: 8
        text: curve.name
        color: Theme.soft
        font.pixelSize: 12
    }

    Words {
        x: 14
        y: 23
        width: parent.width - 28
        text: curve.value
        font.pixelSize: 18
        font.bold: true
    }
}
