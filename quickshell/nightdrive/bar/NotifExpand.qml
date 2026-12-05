import QtQuick

import "../services" 1.0
import "../theme" 1.0

// Тихий разворот уведомлений (Q2/Q3): строки без карточек — капс-имя
// приложения (300 steel) над текстом (400 paper), hairline между записями.
// Высота ≤ 200, длинная история листается. Закрытие: заголовок уведомлений
// в IslandPanel или Esc. Клик/Return по строке — default-action + dismiss;
// крестик — dismiss.
Item {
    id: root

    signal closeRequested()

    width: parent ? parent.width : 0
    // Кап высоты (brief); 0 в закрытом состоянии — IslandPanel.implicitHeight
    // сжимается, островок схлопывается своей анимацией 150 ms. Родитель
    // управляет visible (IslandPanel.notifsOpen) — внутренней байндинг
    // на visible не вешаем (внешнее присваивание сняло бы его).
    height: visible ? Math.min(list.contentHeight, 200) : 0
    clip: true

    onVisibleChanged: {
        if (visible)
            list.forceActiveFocus();
    }

    ListView {
        id: list

        anchors.fill: parent
        spacing: 0
        model: Notifs.history
        interactive: true
        // contentHeight ленив: учитывает только созданные делегаты, а создание
        // ограничено viewport'ом — без cacheBuffer список self-pin'ится на
        // 1–3 строки (урок ревью T5 по списку уведомлений).
        cacheBuffer: 480
        focus: true
        // Скролл колесом оставляем нативным (interactive): Esc — закрыть.
        Keys.onEscapePressed: root.closeRequested()

        delegate: Item {
            id: row

            required property var modelData
            required property int index

            readonly property bool last: ListView.view ? index === ListView.view.count - 1 : true

            function activateEntry() {
                Notifs.invokeDefault(row.modelData.id);
                Notifs.dismiss(row.modelData.id);
            }

            width: ListView.view ? ListView.view.width : 0
            height: entryCol.implicitHeight + 12

            // Клик по строке: default-action (если жива) + dismiss.
            // Объявлен до крестика — тот сверху и перехватывает свой клик.
            MouseArea {
                id: rowArea

                anchors.fill: parent
                hoverEnabled: true
                activeFocusOnTab: true
                cursorShape: Qt.PointingHandCursor
                onClicked: row.activateEntry()
                Keys.onReturnPressed: row.activateEntry()
                Keys.onSpacePressed: row.activateEntry()
            }

            Rectangle {
                anchors.fill: parent
                radius: 6
                color: rowArea.containsMouse || rowArea.activeFocus
                    ? Qt.alpha(Theme.neon, 0.08) : "transparent"
            }

            Column {
                id: entryCol

                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.right: parent.right
                anchors.rightMargin: 28
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Text {
                    width: parent.width
                    // Приложение: капс 300 (лейбл-роль Q1); критичное — blood.
                    text: row.modelData.appName.toUpperCase()
                    color: row.modelData.critical ? Theme.blood : Theme.steel
                    font.family: Theme.displayFont
                    font.weight: Theme.fontLabelWeight
                    font.pixelSize: 11
                    font.letterSpacing: 1.5
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    // Текст: 400 paper (роль Q1); summary + первая строка body.
                    text: row.modelData.summary
                        + (row.modelData.body !== ""
                            ? (row.modelData.summary !== "" ? " — " : "") + row.modelData.body.split("\n")[0]
                            : "")
                    color: Theme.paper
                    font.pixelSize: 13
                    elide: Text.ElideRight
                }
            }

            Text {
                id: dismissLabel
                text: "✕"
                color: dismissMouse.containsMouse || dismissMouse.activeFocus ? Theme.neon : Theme.steel
                font.pixelSize: 11
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter

                MouseArea {
                    id: dismissMouse
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    activeFocusOnTab: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Notifs.dismiss(row.modelData.id)
                    Keys.onReturnPressed: Notifs.dismiss(row.modelData.id)
                    Keys.onSpacePressed: Notifs.dismiss(row.modelData.id)
                }
            }

            // Hairline между записями (не после последней).
            Rectangle {
                visible: !row.last
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.bottom: parent.bottom
                height: 1
                color: Theme.hairline
            }
        }
    }
}
