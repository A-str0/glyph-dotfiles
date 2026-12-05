import QtQuick

Rectangle {
    id: root

    property var notification: null
    property color paper: "#e2e2e9"
    property color steel: "#8e9099"
    property color blood: "#ffb4ab"
    property color backgroundColor: "transparent"
    property color borderColor: "transparent"
    property string displayFont: "Oxanium"
    property int fontNumberWeight: 700
    property int fontLabelWeight: 300

    implicitWidth: notification !== null ? 320 : 0
    implicitHeight: content.implicitHeight + 16
    height: implicitHeight
    width: parent ? parent.width : implicitWidth
    visible: notification !== null
    radius: 8
    color: backgroundColor
    border.width: borderColor.a > 0 ? 1 : 0
    border.color: borderColor

    Column {
        id: content
        anchors.fill: parent
        anchors.margins: 8
        spacing: 2

        Row {
            id: header
            width: parent.width
            spacing: 6

            Text {
                id: appLabel
                objectName: "appLabel"
                width: header.width - criticalMarker.width - header.spacing
                text: root.notification ? (root.notification.appName || "Notification") : ""
                color: root.notification && root.notification.critical ? root.blood : root.steel
                font.family: root.displayFont
                font.weight: root.fontLabelWeight
                font.pixelSize: 10
                font.letterSpacing: 1.2
                font.capitalization: Font.AllUppercase
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
            }

            Rectangle {
                id: criticalMarker
                objectName: "criticalMarker"
                width: 6
                height: 6
                radius: 3
                color: root.blood
                visible: root.notification !== null && root.notification.critical === true
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        Text {
            id: summaryLabel
            objectName: "summaryLabel"
            width: parent.width
            text: root.notification ? (root.notification.summary || "") : ""
            color: root.paper
            font.family: root.displayFont
            font.weight: root.fontNumberWeight
            font.pixelSize: 13
            elide: Text.ElideRight
        }

        Text {
            id: bodyLabel
            objectName: "bodyLabel"
            width: parent.width
            text: root.notification
                ? (root.notification.body || "").replace(/[\r\n]+/g, " ")
                : ""
            color: root.paper
            font.pixelSize: 12
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
    }
}
