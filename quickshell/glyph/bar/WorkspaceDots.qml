import QtQuick

import "../services" 1.0
import "../theme" 1.0

// Точки рабочих столов niri: 6 px, сталь; активный — neon; urgent — blood.
// Размещается по центру нижней рамки (см. Frame.qml).
Row {
    id: root

    property var screen

    spacing: 8

    Repeater {
        model: Niri.workspacesFor(root.screen ? root.screen.name : "")

        delegate: Rectangle {
            width: 6
            height: 6
            radius: 3
            color: modelData.is_urgent ? Theme.blood
                 : modelData.is_active ? Theme.neon
                 : Theme.steel
        }
    }
}
