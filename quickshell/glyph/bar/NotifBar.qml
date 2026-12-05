import Quickshell
import QtQuick

import "../services" 1.0
import "../theme" 1.0
import "../ui" 1.0

// Уведа на свёрнутом островке (спека
// docs/superpowers/specs/2026-12-04-commands-config-notifs-design.md, п.2).
// Заполняет пилюлю: однострочный заголовок и одна строка тела;
// при наведении тело переносится и показывает до девяти строк.
// Таймер жизни и ховер-пауза — в Island.qml (единственный владелец state).
Item {
    id: root

    // Запись уведомления {id, appName, summary, body, critical} или null.
    property var notif: null
    // Ховер-карточка: больше строк и шире.
    property bool expanded: false

    readonly property int padding: 11
    readonly property int gap: 6
    readonly property bool critical: notif !== null && notif.critical === true
    readonly property color textColor: critical ? Theme.blood : Theme.paper
    readonly property string header: notif !== null
        ? (String(notif.appName || "") + (notif.summary ? " · " + notif.summary : "")).replace(/\s+/g, " ")
        : ""
    readonly property string bodyText: notif !== null && typeof notif.body === "string" ? notif.body.trim() : ""

    implicitWidth: expanded ? 560 : 460
    implicitHeight: Math.max(34, textStack.implicitHeight + 2 * padding - 4)

    // Критичное — blood-рамка поверх пилюли (фон/градиент — у Island).
    Rectangle {
        anchors.fill: parent
        visible: root.critical
        color: "transparent"
        border.width: 1
        border.color: Theme.blood
        radius: Theme.radius
    }

    Column {
        id: textStack
        anchors.left: parent.left
        anchors.leftMargin: root.padding
        anchors.right: closeBox.left
        anchors.rightMargin: root.gap
        anchors.verticalCenter: parent.verticalCenter

        Text {
            width: parent.width
            visible: text.length > 0
            text: root.header
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: root.textColor
            font.pixelSize: 13
            font.bold: true
        }

        // maximumLineCount и elide не работают с RichText.
        Text {
            width: parent.width
            visible: root.bodyText.length > 0
            text: root.expanded ? root.bodyText : root.bodyText.replace(/\s+/g, " ")
            textFormat: Text.PlainText
            wrapMode: root.expanded ? Text.Wrap : Text.NoWrap
            maximumLineCount: root.expanded ? 9 : 1
            elide: Text.ElideRight
            color: root.textColor
            font.pixelSize: 13
            lineHeight: 1.15
        }
    }

    // Клик по тексту — default-действие; крестик только закрывает уведу.
    MouseArea {
        anchors.fill: textStack
        enabled: root.notif !== null
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.notif === null) return;
            Notifs.invokeDefault(root.notif.id);
            Notifs.dismiss(root.notif.id);
            root.dismissed();
        }
    }

    signal dismissed()

    Item {
        id: closeBox
        width: 24
        height: 24
        anchors.right: parent.right
        anchors.rightMargin: root.padding - 4
        anchors.top: parent.top
        anchors.topMargin: Math.max(6, (root.implicitHeight - height) / 2)

        MaterialIcon {
            anchors.centerIn: parent
            name: "close"
            pixelSize: 14
            color: Theme.steel
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (root.notif === null) return;
                Notifs.dismiss(root.notif.id);
                root.dismissed();
            }
        }
    }
}
