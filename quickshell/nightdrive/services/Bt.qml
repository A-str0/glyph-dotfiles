pragma Singleton

import Quickshell.Io
import QtQuick
import "../logic/bt.js" as BtLogic
import "../logic/ansi.js" as Ansi

// Состояние Bluetooth через bluetoothctl 5.88 (BlueZ): контроллер hci0.
// powered: Powered из `bluetoothctl show`; devices: [{mac, name, connected}]
// — `bluetoothctl devices` + `devices Connected` (фильтр вместо N вызовов
// info <mac>; проверено в `bluetoothctl help`: devices [Paired/Bonded/
// Trusted/Connected]). Item, а не QtObject: Process/Timer требуют default
// property (см. Net.qml).
Item {
    id: root

    property bool powered: false
    property var devices: []

    function refresh() {
        showProc.running = false;
        showProc.running = true;
        devProc.running = false;
        devProc.running = true;
        connProc.running = false;
        connProc.running = true;
    }

    function setPower(on, cb) {
        act("power", on ? "on" : "off", cb);
    }

    function connect(mac, cb) {
        act("connect", mac, cb);
    }

    function disconnect(mac, cb) {
        act("disconnect", mac, cb);
    }

    // act(mode, arg, cb): один переиспользуемый Process для power/connect/
    // disconnect; bluetoothctl connect к недоступному устройству виснет в
    // ожидании агента (проверено вживую) — таймаут 10 s обязан убивать.
    function act(mode, arg, cb) {
        if (actProc.running) {
            if (typeof cb === "function") cb(false, "busy");
            return;
        }
        actCb = cb;
        actProc.command = ["bluetoothctl", mode, arg];
        actProc.running = false;
        actProc.running = true;
    }

    function finishAct(ok, err) {
        actTimer.stop();
        const cb = actCb;
        actCb = null;
        // Состояние (devices/powered) могло измениться — перечитываем всегда.
        refresh();
        if (typeof cb !== "function") return;
        if (!ok) {
            cb(false, err);
            return;
        }
        const text = Ansi.stripAnsi(actOut.text + "\n" + actErr.text).trim();
        // bluetoothctl connect может печатать Failed при нулевом коде —
        // считаем отказом и по тексту.
        if (actExitCode !== 0 || /failed/i.test(text)) {
            cb(false, text === "" ? "bluetoothctl failed" : text);
            return;
        }
        cb(true, "");
    }

    // Сборка devices после завершения всех трёх читающих процессов:
    // последний exited объединяет списки, остальные ещё ждут.
    function applyReadout() {
        if (showProc.running || devProc.running || connProc.running) return;
        root.powered = BtLogic.parsePowered(Ansi.stripAnsi(showOut.text)) === true;
        const all = BtLogic.parseDevices(Ansi.stripAnsi(devOut.text));
        const connectedMacs = new Set(
            BtLogic.parseDevices(Ansi.stripAnsi(connOut.text)).map(d => d.mac),
        );
        root.devices = all.map(d => ({
            mac: d.mac,
            name: d.name,
            connected: connectedMacs.has(d.mac),
        }));
    }

    property int actExitCode: 0
    property var actCb: null

    Process {
        id: showProc
        command: ["bluetoothctl", "show"]

        stdout: StdioCollector {
            id: showOut
        }

        onRunningChanged: if (running) showTimer.restart()
        onExited: root.applyReadout()
    }

    Timer {
        // Зависший bluetoothctl (демон недоступен) — молча оставляем прежнее
        // состояние, UI не виснет.
        id: showTimer
        interval: 10000
        onTriggered: if (showProc.running) showProc.running = false
    }

    Process {
        id: devProc
        command: ["bluetoothctl", "devices"]

        stdout: StdioCollector {
            id: devOut
        }

        onRunningChanged: if (running) devTimer.restart()
        onExited: root.applyReadout()
    }

    Timer {
        id: devTimer
        interval: 10000
        onTriggered: if (devProc.running) devProc.running = false
    }

    Process {
        id: connProc
        command: ["bluetoothctl", "devices", "Connected"]

        stdout: StdioCollector {
            id: connOut
        }

        onRunningChanged: if (running) connTimer.restart()
        onExited: root.applyReadout()
    }

    Timer {
        id: connTimer
        interval: 10000
        onTriggered: if (connProc.running) connProc.running = false
    }

    // Как Net.qml:200: без стартового refresh() чип BT показывает false до
    // первого действия пользователя, хотя радио может быть включено.
    Component.onCompleted: refresh()

    Process {
        id: actProc
        command: []

        stdout: StdioCollector {
            id: actOut
        }
        stderr: StdioCollector {
            id: actErr
        }

        onRunningChanged: if (running) actTimer.restart()
        onExited: exitCode => {
            root.actExitCode = exitCode;
            root.finishAct(true, "");
        }
    }

    Timer {
        id: actTimer
        interval: 10000
        onTriggered: {
            if (actProc.running) actProc.running = false;
            root.finishAct(false, "timeout");
        }
    }
}
