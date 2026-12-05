pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "../logic/wall.js" as WallLogic

// Обои: список ~/Pictures/Wallpapers и применение через ~/.local/bin/wallpaper
// (смена swaybg + перегенерация палитры matugen → starship/niri/kitty/Palette.qml).
// list(cb): cb(ok, [{name, path, current}] | строка ошибки).
// set(path, cb) / next(cb): cb(ok, сообщение). После успешного set/next
// список перечитывается сам — маркер «текущие» обновляется без помощи UI.
Item {
    id: root

    // Последний успешный список — источник deps.walls для строк args-режима
    // wp лаунчера (RegistryHost.maybeFetchWalls).
    property var walls: []
    // Путь текущих обоев (из state-файла скрипта; пусто — неизвестно).
    property string current: ""

    function list(cb) {
        if (listProc.running) {
            if (cb) cb(false, "busy");
            return;
        }
        listCb = cb;
        listProc.command = [wallScript(), "list"];
        listProc.running = false;
        listProc.running = true;
    }

    function set(path, cb) {
        runAction(["set", path], cb);
    }

    function next(cb) {
        runAction(["next"], cb);
    }

    function runAction(args, cb) {
        if (actProc.running) {
            if (cb) cb(false, "busy");
            return;
        }
        actCb = cb;
        actProc.command = [wallScript()].concat(args);
        actProc.running = false;
        actProc.running = true;
    }

    // Скрипт лежит в ~/.local/bin; HOME через env — захардкоженный путь
    // был замечен ревью в другом проекте (медиа-плеер P2).
    function wallScript() {
        return Quickshell.env("HOME") + "/.local/bin/wallpaper";
    }

    property var listCb: null
    property var actCb: null

    // Зависший скрипт — молча рвём, UI не виснет (паттерн Net.qml).
    // matugen + перезапуск swaybg могут быть небыстрыми, act-таймер щедрее.
    Timer {
        id: listTimer
        interval: 10000
        onTriggered: if (listProc.running) listProc.running = false
    }

    Timer {
        id: actTimer
        interval: 60000
        onTriggered: if (actProc.running) actProc.running = false
    }

    Process {
        id: listProc
        command: []

        stdout: StdioCollector { id: listOut }
        stderr: StdioCollector { id: listErr }

        onRunningChanged: {
            if (running) {
                listTimer.restart();
                return;
            }
            const cb = root.listCb;
            root.listCb = null;
            if (!cb) return;
            // Источник истины — stdout со строками «name<TAB>…<TAB>path».
            // exitCode у quickshell Process может быть ещё undefined в
            // момент running=false (race) и падать на валидном выводе.
            const txt = listOut.text || "";
            if (txt.indexOf("\t") !== -1) {
                root.walls = WallLogic.parseList(txt);
                const cur = root.walls.find(w => w.current);
                if (cur) root.current = cur.path;
                cb(true, root.walls);
            } else if (txt.trim() === "" && listErr.text.trim() === "") {
                // Пустой каталог — нормальный листинг (скрипт: exit 0, без вывода),
                // не ошибка CLI (финальное ревью п.5); информер собирает buildRows.
                root.walls = [];
                cb(true, root.walls);
            } else {
                cb(false, (listErr.text.trim() || "wallpaper list failed")
                    + " [out: " + txt.slice(0, 60) + "]");
            }
        }
    }

    Process {
        id: actProc
        command: []

        stdout: StdioCollector { id: actOut }
        stderr: StdioCollector { id: actErr }

        onRunningChanged: {
            if (running) {
                actTimer.restart();
                return;
            }
            const cb = root.actCb;
            root.actCb = null;
            // Успех = пустой stderr (die() скрипта пишет только туда);
            // exitCode в quickshell может быть undefined из-за race —
            // опора только на вывод, см. listProc выше.
            const errTxt = actErr.text.trim();
            const ok = errTxt === "";
            const msg = (ok ? actOut.text : errTxt).trim();
            if (ok) {
                // Маркер «текущие» и палитра обновились — перечитываем список.
                root.list(null);
            }
            if (cb) cb(ok, msg || (ok ? "ok" : "wallpaper failed"));
        }
    }
}
