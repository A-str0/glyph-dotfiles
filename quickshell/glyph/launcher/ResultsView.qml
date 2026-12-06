import Quickshell
import Quickshell.Widgets
import QtQuick

import "../theme" 1.0
import "../ui" 1.0

Rectangle {
    id: result

    required property var row
    required property bool selected
    signal activated()

    readonly property string appIconSource: row.kind !== "app" || row.icon === "" ? ""
        : row.icon.startsWith("/") ? "file://" + row.icon : Quickshell.iconPath(row.icon, true)

    color: selected ? Qt.alpha(Theme.paper, 0.08)
        : rowHover.hovered ? Qt.alpha(Theme.paper, 0.04) : "transparent"
    radius: 6

    HoverHandler { id: rowHover }
    TapHandler { onTapped: result.activated() }

    Rectangle {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 2
        height: 16
        radius: 1
        visible: result.selected
        color: Theme.steel
    }

    Item {
        id: leadingIcon

        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        width: 24
        height: 24

        Image {
            anchors.fill: parent
            visible: result.row.thumb !== ""
            source: visible ? "file://" + result.row.thumb : ""
            sourceSize.width: 24
            sourceSize.height: 24
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
        }

        IconImage {
            id: appIcon

            anchors.fill: parent
            source: result.appIconSource
            asynchronous: true
        }

        MaterialIcon {
            anchors.centerIn: parent
            visible: result.row.kind === "app" ? appIcon.status !== Image.Ready
                : result.row.thumb === ""
            name: !visible ? "" : result.row.kind === "app" ? "monitor" : result.row.icon
            color: Theme.paper
        }
    }

    Text {
        anchors.left: leadingIcon.right
        anchors.right: hintText.left
        anchors.leftMargin: 10
        anchors.rightMargin: hintText.visible ? 10 : 0
        anchors.verticalCenter: parent.verticalCenter
        text: result.row.title
        color: Theme.paper
        font.family: Theme.displayFont
        font.pixelSize: 14
        elide: Text.ElideRight
    }

    Text {
        id: hintText

        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, parent.width * 0.4)
        visible: text !== ""
        text: result.row.hint
        horizontalAlignment: Text.AlignRight
        color: Theme.steel
        font.family: Theme.displayFont
        font.pixelSize: 12
        elide: Text.ElideLeft
    }
}
