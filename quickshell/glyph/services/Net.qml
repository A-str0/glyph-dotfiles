pragma Singleton

import Quickshell.Io
import QtQuick
import "../logic/net.js" as NetLogic
import "../logic/ansi.js" as Ansi

// Состояние Wi-Fi через iwd (NetworkManager на системе нет; адаптер phy0,
// станция wlan0 — захардкожены и проверены вживую).
// state: "connected" | "disconnected" | "off" (нет станции/адаптера/ответа iwctl).
// powered: свойство Powered адаптера (вкл/выкл радио независимо от станции).
// Item, а не QtObject: QtObject не имеет default property и не принимает
// детей-объектов (Process/Timer) — на этом падает компиляция синглтона.
Item {
    id: root

    property string ssid: ""
    property string state: "off"
    property bool powered: true
    // RSSI текущей сети (dBm, ≤0; 0 — неизвестно) из station show.
    property real rssi: 0

    // Панель показывает состояние по факту refresh(); живое обновление —
    // при входе в args-режим wifi лаунчера и после connect/setPower.
    function refresh() {
        showProc.running = false;
        showProc.running = true;
        adapterProc.running = false;
        adapterProc.running = true;
    }

    // Включение/выключение радио адаптера. Форма `iwctl adapter phy0 power`
    // в iwctl 3.12 невалидна (проверено вживую: Invalid command) — рабочая
    // форма set-property Powered on|off; завершение перечитывает состояние.
    function setPower(on) {
        powerProc.running = false;
        powerProc.command = ["iwctl", "adapter", "phy0", "set-property", "Powered", on ? "on" : "off"];
        powerProc.running = true;
    }

    // networks(cb): cb(ok, result) — при ok result = [{ssid, security, signal,
    // connected}] (logic/net.js), иначе строка ошибки. Таймаут 10 s, ошибки и
    // пустой вывод — через cb(false, err): UI не должен виснуть (Review Focus 5).
    function networks(cb) {
        if (netProc.running) {
            cb(false, "busy");
            return;
        }
        netCb = cb;
        netProc.running = false;
        netProc.running = true;
    }

    // connect(ssid, pass, cb): cb(ok, err). Открытая сеть — без --passphrase.
    // iwd сам принимает подключение к известной сети; вывод iwctl при ошибке
    // идёт в stdout (проверено на отсутствующей станции).
    function connect(ssid, pass, cb) {
        if (connProc.running) {
            cb(false, "busy");
            return;
        }
        connCb = cb;
        connProc.command = pass === ""
            ? ["iwctl", "station", "wlan0", "connect", ssid]
            : ["iwctl", "--passphrase", pass, "station", "wlan0", "connect", ssid];
        connProc.running = false;
        connProc.running = true;
    }

    // Единый завершающий вызов колбэка: таймер/exit не должны отвечать дважды.
    // kill по таймауту обнуляет cb до onExited — поздний exit молчит.
    function finishNet(ok, err) {
        netTimer.stop();
        const cb = netCb;
        netCb = null;
        if (!cb) return;
        if (!ok) {
            cb(false, err);
            return;
        }
        const text = Ansi.stripAnsi(netOut.text).trim();
        // Не-нулевой код или пустой stdout — ошибка iwctl, текст отдаём как есть.
        if (netExitCode !== 0 || text === "") {
            cb(false, text === "" ? "iwctl failed" : text);
            return;
        }
        cb(true, NetLogic.parseNetworks(text));
    }

    function finishConn(ok, err) {
        connTimer.stop();
        const cb = connCb;
        connCb = null;
        // Результат (успех/отказ) отражается и в refresh() состояния.
        refresh();
        if (!cb) return;
        if (!ok) {
            cb(false, err);
            return;
        }
        const text = Ansi.stripAnsi(connOut.text + "\n" + connErr.text).trim();
        if (connExitCode !== 0) {
            cb(false, text === "" ? "connect failed" : text);
            return;
        }
        cb(true, "");
    }

    // Коды выхода — параметр сигнала exited, дожидаемся их в finishNet/finishConn.
    property int netExitCode: 0
    property int connExitCode: 0
    property var netCb: null
    property var connCb: null

    Process {
        id: showProc
        command: ["iwctl", "station", "wlan0", "show"]

        stdout: StdioCollector {
            onStreamFinished: root.applyShow(this.text)
        }

        onRunningChanged: if (running) showTimer.restart()
    }

    Timer {
        // Зависший iwctl (iwd не отвечает) — молча оставляем прежнее
        // состояние, UI не виснет (паттерн Bt.qml).
        id: showTimer
        interval: 10000
        onTriggered: if (showProc.running) showProc.running = false
    }

    // Свойство Powered адаптера — источник для toggle-строки /wifi (State
    // станции при выключенном адаптере не «off», поэтому читаем сам адаптер).
    Process {
        id: adapterProc
        command: ["iwctl", "adapter", "phy0", "show"]

        stdout: StdioCollector {
            onStreamFinished: {
                const powered = NetLogic.parseAdapterPowered(Ansi.stripAnsi(this.text));
                if (powered !== null) root.powered = powered;
            }
        }

        onRunningChanged: if (running) adapterTimer.restart()
    }

    Timer {
        id: adapterTimer
        interval: 10000
        onTriggered: if (adapterProc.running) adapterProc.running = false
    }

    // Смена питания применяется быстрее, чем успевает завершиться iwctl,
    // поэтому состояние перечитываем после завершения процесса.
    Process {
        id: powerProc
        command: []

        stdout: StdioCollector {}
        onRunningChanged: {
            if (running) powerTimer.restart();
            else root.refresh();
        }
    }

    Timer {
        id: powerTimer
        interval: 10000
        onTriggered: if (powerProc.running) powerProc.running = false
    }

    Process {
        id: netProc
        // argv обязателен: пустой command никогда не запустит iwctl (нашёл ревью T9).
        command: ["iwctl", "station", "wlan0", "get-networks"]

        stdout: StdioCollector {
            id: netOut
        }

        onRunningChanged: if (running) netTimer.restart()
        onExited: exitCode => {
            root.netExitCode = exitCode;
            root.finishNet(true, "");
        }
    }

    Timer {
        // 10 s: iwctl при живом iwd отвечает за доли секунды; зависший
        // процесс убиваем и отвечаем колбэком, UI не виснет.
        id: netTimer
        interval: 10000
        onTriggered: {
            if (netProc.running) netProc.running = false;
            root.finishNet(false, "timeout");
        }
    }

    Process {
        id: connProc
        command: []

        stdout: StdioCollector {
            id: connOut
        }
        stderr: StdioCollector {
            id: connErr
        }

        onRunningChanged: if (running) connTimer.restart()
        onExited: exitCode => {
            root.connExitCode = exitCode;
            root.finishConn(true, "");
        }
    }

    Timer {
        id: connTimer
        interval: 10000
        onTriggered: {
            if (connProc.running) connProc.running = false;
            root.finishConn(false, "timeout");
        }
    }

    Component.onCompleted: refresh()

    // Разбор вывода `iwctl station wlan0 show`.
    function applyShow(raw) {
        // Пустой текст = нас убил guard-таймер по зависшему iwctl: молча
        // оставляем прежнее состояние вместо ложного «wifi off».
        if (raw === "") return;
        // iwctl красит вывод ANSI-кодами даже в pipe — чистим перед парсингом.
        const text = Ansi.stripAnsi(raw);
        const state = text.match(/^\s*State\s+(.+)$/m);
        if (!state) {
            // Строки State нет — станции нет (адаптер выключен, драйвер не поднялся
            // или iwctl не смог ответить).
            root.state = "off";
            root.ssid = "";
            root.rssi = 0;
            return;
        }
        if (state[1].trim() !== "connected") {
            root.state = "disconnected";
            root.ssid = "";
            root.rssi = 0;
            return;
        }
        root.state = "connected";
        const net = text.match(/^\s*Connected network\s+(.+)$/m);
        root.ssid = net ? net[1].trim() : "";
        // RSSI-строки может не быть (старый iwd): оставляем прежнее значение.
        const rssi = NetLogic.parseStationRssi(text);
        if (rssi !== null) root.rssi = rssi;
    }
}
