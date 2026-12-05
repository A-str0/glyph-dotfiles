pragma Singleton

import Quickshell.Io
import QtQuick

import "../logic/sysinfo.js" as SysInfoLogic

// CPU/RAM samples for the expanded status row and collapsed pill.
// Island.qml keeps /proc polling active because the collapsed pill shows RAM.
// /proc читается через FileView: Timer дёргает reload(), свежие данные
// приходят в обработчике loaded() (reload асинхронный — text() из
// onTriggered вернул бы старое содержимое).
// Item, а не QtObject: QtObject не имеет default property и не принимает
// детей-объектов (FileView/Timer) — на этом падает компиляция синглтона.
Item {
    id: root

    // CPU: % занятости между двумя последними сэмплами; RAM: доля занятой памяти.
    // Гарантированно в [0..100], 0 до первых данных — см. logic/sysinfo.js.
    property real cpu: 0
    property real mem: 0
    // Island.qml enables polling so the collapsed RAM value stays fresh.
    property bool active: false

    // Предыдущий сэмпл первой строки /proc/stat; "" = пары ещё нет, cpu не считаем.
    property string prevStat: ""

    FileView {
        id: statFile
        path: "/proc/stat"

        onLoaded: {
            const cur = statFile.text();
            if (root.prevStat !== "") {
                root.cpu = SysInfoLogic.cpuPercent(root.prevStat, cur);
            }
            root.prevStat = cur;
        }
    }

    FileView {
        id: meminfoFile
        path: "/proc/meminfo"

        onLoaded: root.mem = SysInfoLogic.memPercent(meminfoFile.text())
    }

    Timer {
        interval: 2000
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            statFile.reload();
            meminfoFile.reload();
        }
    }
}
