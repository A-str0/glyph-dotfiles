import Quickshell.Services.Mpris
import QtQuick

import "../logic/media.js" as MediaLogic
import "../services" 1.0
import "../theme" 1.0

// Expanded island: status, tray, and notifications only.
Item {
    id: root

    required property date clockDate
    property bool notifsOpen: false
    property var notifSlot: null

    readonly property bool hasNotifications: Notifs.history.length > 0 || Notifs.liveCount > 0
    readonly property var players: Mpris.players.values
    readonly property var selectedPlayer: players.find(player => player.isPlaying)
        || players[0] || null
    readonly property string collapsedTrackTitle: MediaLogic.collapsedTrackTitle(
        selectedPlayer !== null && selectedPlayer.isPlaying,
        selectedPlayer !== null ? selectedPlayer.trackTitle : "")

    implicitWidth: Math.max(statusRow.implicitWidth, trayDock.implicitWidth,
        notificationsHeader.visible ? notificationsHeader.naturalWidth : 0,
        notificationPreview.visible ? notificationPreview.implicitWidth : 0)
    implicitHeight: content.implicitHeight

    Column {
        id: content
        width: root.width
        spacing: 8

        StatusRow {
            id: statusRow
            width: parent.width
            height: implicitHeight
            clockDate: root.clockDate
            cpuPercent: SysInfo.cpu
            ramPercent: SysInfo.mem
            paper: Theme.paper
            steel: Theme.steel
            displayFont: Theme.displayFont
            fontNumberWeight: Theme.fontNumberWeight
            fontLabelWeight: Theme.fontLabelWeight
        }

        TrayDock {
            id: trayDock
            width: parent.width
        }

        Row {
            id: notificationsHeader

            width: parent.width
            height: 34
            spacing: 12
            visible: root.hasNotifications
            readonly property real naturalWidth: notificationsToggle.implicitWidth
                + (clearNotifications.visible
                    ? clearNotifications.implicitWidth + 2 * spacing : spacing)

            Text {
                id: notificationsToggle

                anchors.verticalCenter: parent.verticalCenter
                text: "NOTIFICATIONS  ·  " + Notifs.liveCount + " new"
                    + (root.notifsOpen ? "  ▾" : "  ▸")
                color: toggleMouse.containsMouse || toggleMouse.activeFocus
                    ? Theme.neon : (root.notifsOpen ? Theme.paper : Theme.steel)
                font.family: Theme.displayFont
                font.weight: Theme.fontLabelWeight
                font.pixelSize: 11
                font.letterSpacing: 1

                MouseArea {
                    id: toggleMouse
                    anchors.fill: parent
                    anchors.margins: -8
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.notifsOpen = !root.notifsOpen
                    activeFocusOnTab: true
                    Keys.onReturnPressed: root.notifsOpen = !root.notifsOpen
                    Keys.onSpacePressed: root.notifsOpen = !root.notifsOpen
                }
            }

            Item {
                width: Math.max(0, parent.width - notificationsToggle.implicitWidth
                    - (clearNotifications.visible ? clearNotifications.implicitWidth : 0)
                    - (clearNotifications.visible ? 2 : 1) * parent.spacing)
                height: 1
            }

            Text {
                id: clearNotifications

                anchors.verticalCenter: parent.verticalCenter
                visible: Notifs.history.length > 0
                text: "Clear all"
                color: clearMouse.activeFocus || clearMouse.containsMouse ? Theme.neon : Theme.steel
                font.family: Theme.displayFont
                font.pixelSize: 11

                MouseArea {
                    id: clearMouse
                    anchors.fill: parent
                    anchors.margins: -8
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Notifs.dismissAll();
                        root.notifsOpen = false;
                    }
                    activeFocusOnTab: true
                    Keys.onReturnPressed: {
                        Notifs.dismissAll();
                        root.notifsOpen = false;
                    }
                    Keys.onSpacePressed: {
                        Notifs.dismissAll();
                        root.notifsOpen = false;
                    }
                }
            }
        }

        NotificationPreview {
            id: notificationPreview
            width: parent.width
            height: implicitHeight
            notification: root.notifSlot
            paper: Theme.paper
            steel: Theme.steel
            blood: Theme.blood
            backgroundColor: Qt.alpha(Theme.plasma, 0.06)
            borderColor: Theme.hairline
            displayFont: Theme.displayFont
            fontNumberWeight: Theme.fontNumberWeight
            fontLabelWeight: Theme.fontLabelWeight
        }

        NotifExpand {
            width: parent.width
            visible: root.notifsOpen && root.hasNotifications
            onCloseRequested: root.notifsOpen = false
        }
    }
}
