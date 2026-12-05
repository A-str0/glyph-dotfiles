import QtQuick
import QtQuick.Shapes

import "../theme" 1.0

// A passive label whose shoulders stay attached to the frame as it retracts.
Item {
    id: root
    property bool shown: false
    property bool growsUp: false
    property string corner: ""
    readonly property real rim: Theme.frameWidth - 0.5
    readonly property real openness: depth / openDepth
    readonly property real cornerRest: Theme.frameWidth + Theme.radius
    readonly property real cornerOpen: Math.max(84, rim + label.implicitWidth + 45)
    readonly property real reach: cornerRest + (cornerOpen - cornerRest) * openness
    readonly property real openDepth: corner === "" && text.includes("\n") ? 44 : 30
    property string text: ""
    property color accent: Theme.paper
    width: corner === "" ? Math.max(76, label.implicitWidth + 40) : reach
    height: corner === "" ? openDepth : reach
    visible: depth > 0.1

    property real depth: shown ? openDepth : 0
    Behavior on depth {
        NumberAnimation {
            duration: root.shown ? 280 : 190
            easing.type: root.shown ? Easing.OutBack : Easing.InOutCubic
            easing.overshoot: 0.65
        }
    }

    Shape {
        anchors.fill: parent
        visible: root.corner === ""
        transform: Scale { origin.y: root.height / 2; yScale: root.growsUp ? -1 : 1 }
        ShapePath {
            strokeWidth: -1
            fillColor: Theme.ink
            startX: 0; startY: 0
            PathCubic { control1X: 13; control1Y: 0; control2X: 10; control2Y: root.depth; x: 25; y: root.depth }
            PathLine { x: root.width - 25; y: root.depth }
            PathCubic { control1X: root.width - 10; control1Y: root.depth; control2X: root.width - 13; control2Y: 0; x: root.width; y: 0 }
            PathLine { x: 0; y: 0 }
        }
    }

    Shape {
        anchors.fill: parent
        visible: root.corner !== ""
        transform: Scale { origin.x: root.width / 2; xScale: root.corner === "right" ? -1 : 1 }
        ShapePath {
            strokeWidth: -1
            fillColor: Theme.ink
            startX: root.reach; startY: root.rim
            PathCubic {
                control1X: root.reach * 0.70; control1Y: root.rim
                control2X: root.reach * 0.69; control2Y: root.reach * 0.37
                x: root.reach * 0.53; y: root.reach * 0.53
            }
            PathCubic {
                control1X: root.reach * 0.37; control1Y: root.reach * 0.69
                control2X: root.rim; control2Y: root.reach * 0.70
                x: root.rim; y: root.reach
            }
            PathLine { x: root.rim; y: root.rim }
            PathLine { x: root.reach; y: root.rim }
        }
    }

    Text {
        id: label
        readonly property real inset: root.rim + 10 + 3 * Math.min(1, root.openness)
        x: root.corner === "" ? (root.width - width) / 2
            : root.corner === "left" ? inset : root.width - inset - width
        y: root.corner !== "" ? inset - 2
            : (root.growsUp ? root.height - root.depth : 0) + (root.depth - height) / 2
        opacity: Math.max(0, Math.min(1, (root.openness - 0.65) / 0.35))
        scale: 0.94 + 0.06 * opacity
        horizontalAlignment: Text.AlignHCenter
        text: root.text
        textFormat: Text.PlainText
        color: root.accent
        font.pixelSize: 12
        font.weight: Font.DemiBold
    }
}
