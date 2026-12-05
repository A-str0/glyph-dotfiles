import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick

import "../theme" 1.0

// Трей-док — строка развёрнутого островка: inline-иконки 20px (ЛКМ activate /
// ПКМ и onlyMenu — меню через QsMenuAnchor), максимум 5 + «+N». «+N» открывает
// PopupWindow-список скрытых иконок. Док скрыт только при пустом трее, поэтому
// трей остаётся доступен и во время показа уведомления. Высота 40, ширина от
// контента. Popup — своё окно; при исчезновении дока
// (например, после очистки трея) закрываем явно — фон островка его не клипует.
Item {
    id: root

    visible: SystemTray.items.values.length > 0
    height: visible ? 40 : 0
    readonly property int hPad: 12
    implicitWidth: dockRow.implicitWidth + 2 * hPad

    onVisibleChanged: if (!visible) overflowPopup.visible = false

    // Максимум 5 иконок + «+N» за переполнение (Q2).
    readonly property var trayItems: SystemTray.items.values.slice(0, 5)
    readonly property int trayOverflow: Math.max(0, SystemTray.items.values.length - 5)
    readonly property var overflowItems: SystemTray.items.values.slice(5)

    Row {
        id: dockRow

        anchors.left: parent.left
        anchors.leftMargin: root.hPad
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        Repeater {
            model: root.trayItems

            delegate: Item {
                id: trayItem

                required property SystemTrayItem modelData
                readonly property bool hasMenu: modelData.hasMenu && modelData.menu !== null

                width: 20
                height: 20

                Image {
                    anchors.fill: parent
                    source: trayItem.modelData.icon
                    sourceSize.width: 20
                    sourceSize.height: 20
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }

                QsMenuAnchor {
                    id: menuAnchor

                    menu: trayItem.hasMenu ? trayItem.modelData.menu : null
                    anchor.item: trayItem
                    anchor.edges: Edges.Bottom | Edges.Left
                    anchor.gravity: Edges.Bottom | Edges.Right
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        // onlyMenu-пункты не реагируют на activate — им меню
                        // и левой кнопкой; ПКМ без меню — no-op.
                        if ((mouse.button === Qt.RightButton || trayItem.modelData.onlyMenu)
                            && trayItem.hasMenu)
                            menuAnchor.open();
                        else if (mouse.button === Qt.LeftButton)
                            trayItem.modelData.activate();
                    }
                }
            }
        }

        Text {
            id: overflowLabel

            anchors.verticalCenter: parent.verticalCenter
            visible: root.trayOverflow > 0
            text: "+" + root.trayOverflow
            color: Theme.steel
            font.pixelSize: 11

            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                cursorShape: Qt.PointingHandCursor
                onClicked: overflowPopup.visible = !overflowPopup.visible
            }
        }
    }

    // Меню пунктов поповера: один якорь на «+N» (окно дока, живёт независимо
    // от поповера) — menu подменяется перед open, поповер к этому моменту
    // закрыт (см. onClicked overflow-строки).
    QsMenuAnchor {
        id: overflowMenuAnchor

        menu: null
        anchor.item: overflowLabel
        anchor.edges: Edges.Bottom | Edges.Left
        anchor.gravity: Edges.Bottom | Edges.Right
    }

    // Popup «+N»: список скрытых иконок (иконка + title). Закрытие: выбор
    // действия, Esc, клик мимо (grabFocus) или исчезновение дока.
    PopupWindow {
        id: overflowPopup

        visible: false
        anchor.item: overflowLabel
        anchor.edges: Edges.Bottom | Edges.Left
        anchor.gravity: Edges.Bottom | Edges.Right
        anchor.adjustment: PopupAdjustment.Flip
        grabFocus: true
        color: "transparent"
        implicitWidth: overflowBox.width
        implicitHeight: overflowBox.height

        onVisibleChanged: if (visible) overflowList.forceActiveFocus()

        Rectangle {
            id: overflowBox

            radius: 12
            color: Theme.ink
            border.width: 1
            border.color: Theme.hairline

            Column {
                id: overflowList

                anchors.fill: parent
                anchors.margins: 6
                spacing: 0
                focus: true

                Keys.onEscapePressed: overflowPopup.visible = false

                Repeater {
                    model: root.overflowItems

                    delegate: Item {
                        id: overflowRow

                        required property SystemTrayItem modelData
                        readonly property bool hasMenu: modelData.hasMenu && modelData.menu !== null

                        width: overflowRowContent.implicitWidth + 8
                        height: 26

                        Row {
                            id: overflowRowContent

                            anchors.verticalCenter: parent.verticalCenter
                            x: 4
                            spacing: 8

                            Image {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                source: overflowRow.modelData.icon
                                sourceSize.width: 16
                                sourceSize.height: 16
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: overflowRow.modelData.title !== ""
                                    ? overflowRow.modelData.title : overflowRow.modelData.id
                                color: Theme.paper
                                font.pixelSize: 12
                                elide: Text.ElideRight
                                width: Math.min(implicitWidth, 160)
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                // ЛКМ — activate и закрыть поповер; только-меню
                                // и ПКМ — меню пункта (якорь — «+N» в доке:
                                // menu подменяем, поповер закрываем, затем open).
                                if (mouse.button === Qt.LeftButton && !overflowRow.modelData.onlyMenu) {
                                    overflowRow.modelData.activate();
                                    overflowPopup.visible = false;
                                } else if (overflowRow.hasMenu) {
                                    overflowMenuAnchor.menu = overflowRow.modelData.menu;
                                    overflowPopup.visible = false;
                                    overflowMenuAnchor.open();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
