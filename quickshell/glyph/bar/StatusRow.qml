import QtQuick

Item {
    id: root

    required property date clockDate
    required property real cpuPercent
    required property real ramPercent

    property color paper: "#e2e2e9"
    property color steel: "#8e9099"
    property string displayFont: "Oxanium"
    property int fontNumberWeight: 700
    property int fontLabelWeight: 300

    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight
    height: implicitHeight

    Row {
        id: content
        spacing: 14

        Text {
            objectName: "timeLabel"
            text: Qt.formatDateTime(root.clockDate, "hh:mm")
            color: root.paper
            font.family: root.displayFont
            font.weight: root.fontNumberWeight
            font.pixelSize: 20
            anchors.verticalCenter: parent.verticalCenter
        }

        Rectangle {
            width: 1
            height: 20
            color: Qt.alpha(root.steel, 0.35)
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            objectName: "cpuLabel"
            text: "CPU " + Math.round(root.cpuPercent) + "%"
            color: root.paper
            font.family: root.displayFont
            font.weight: root.fontLabelWeight
            font.pixelSize: 12
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            objectName: "ramLabel"
            text: "RAM " + Math.round(root.ramPercent) + "%"
            color: root.paper
            font.family: root.displayFont
            font.weight: root.fontLabelWeight
            font.pixelSize: 12
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
