pragma Singleton

import Quickshell.Io
import QtQuick

import "../logic/niri.js" as NiriLogic

// Singleton-сервис состояния niri: подписка на event-stream + разовые снапшоты
// workspaces/windows/outputs. Свойства хранят сырой JSON niri (window_size вложен в layout).
// Item, а не QtObject: QtObject не имеет default property и не принимает
// детей-объектов (Process/Timer) — с этим корнем синглтон не компилировался.
// Публичный интерфейс без изменений.
Item {
    id: root

    property var workspaces: []
    property var windows: []
    property var outputs: ({})
    readonly property string focusedOutputName: NiriLogic.focusedOutputName(workspaces)

    // --- Публичный интерфейс ---

    // Скрыть ли рамку на этом выходе: сфокусированное окно на активном workspace
    // выхода занимает весь logical-выход (maximize-to-edges) — рамка там не нужна.
    function frameHidden(outputName) {
        var activeWs = null;
        for (var i = 0; i < workspaces.length; i++) {
            if (workspaces[i].output === outputName && workspaces[i].is_active) {
                activeWs = workspaces[i];
                break;
            }
        }
        if (!activeWs) return false;

        var focusedWin = null;
        for (var j = 0; j < windows.length; j++) {
            if (windows[j].is_focused && windows[j].workspace_id === activeWs.id) {
                focusedWin = windows[j];
                break;
            }
        }
        if (!focusedWin) return false;

        var o = outputs[outputName];
        if (!o || !o.logical) return false;

        // window_size в реальном JSON лежит в layout, а coversOutput ждёт плоское поле.
        return NiriLogic.coversOutput(
            { is_focused: true, window_size: focusedWin.layout.window_size },
            o.logical,
        );
    }

    // Рабочие столы этого выхода, отсортированные по idx (модель для точек).
    function workspacesFor(outputName) {
        var list = [];
        for (var i = 0; i < workspaces.length; i++) {
            if (workspaces[i].output === outputName) list.push(workspaces[i]);
        }
        list.sort(function (a, b) { return a.idx - b.idx; });
        return list;
    }

    // --- Разбор event-stream ---

    // Одна строка JSON вида {"EventName":{payload}}.
    function handleEvent(line) {
        var evt;
        try {
            evt = JSON.parse(line);
        } catch (e) {
            return; // при обрыве стрима возможна неполная строка.
        }
        var name = Object.keys(evt)[0];
        if (!name) return;
        var p = evt[name];

        if (name === "WorkspacesChanged") {
            workspaces = p.workspaces;
        } else if (name === "WorkspaceActivated") {
            applyActivation(p.id, p.focused);
        } else if (name === "WorkspaceUrgencyChanged") {
            applyWorkspaceUrgency(p.id, p.urgent);
        } else if (name === "WindowsChanged") {
            windows = p.windows;
        } else if (name === "WindowOpenedOrChanged") {
            upsertWindow(p.window);
        } else if (name === "WindowClosed") {
            removeWindow(p.id);
        } else if (name === "WindowFocusChanged") {
            applyWindowFocus(p.id);
        } else if (name === "WindowLayoutsChanged") {
            applyWindowLayouts(p.changes);
        } else if (name === "OutputsChanged") {
            // В niri 26.04 этого события нет (outputs только в снапшоте) — задел на будущее.
            if (p.outputs) outputs = p.outputs;
        }
    }

    // WorkspaceActivated {id, focused}: у workspace этого выхода is_active = (id == его id);
    // при смене фокуса — is_focused глобально. Копия массива обязательна: in-place
    // мутация элементов var-массива не уведомляет QML-биндинги.
    function applyActivation(id, focused) {
        var targetOutput = null;
        for (var i = 0; i < workspaces.length; i++) {
            if (workspaces[i].id === id) { targetOutput = workspaces[i].output; break; }
        }
        if (targetOutput === null) return;
        var list = workspaces.slice();
        for (var j = 0; j < list.length; j++) {
            if (list[j].output === targetOutput) list[j].is_active = (list[j].id === id);
            if (focused) list[j].is_focused = (list[j].id === id);
        }
        workspaces = list;
    }

    function applyWorkspaceUrgency(id, urgent) {
        var list = workspaces.slice();
        for (var i = 0; i < list.length; i++) {
            if (list[i].id === id) list[i].is_urgent = urgent;
        }
        workspaces = list;
    }

    function upsertWindow(win) {
        if (!win || win.id === undefined) return;
        var list = windows.slice();
        var found = false;
        for (var i = 0; i < list.length; i++) {
            if (list[i].id === win.id) { list[i] = win; found = true; break; }
        }
        if (!found) list.push(win);
        // Сфокусировано всегда одно окно — при фокусе нового гасим остальные.
        if (win.is_focused) {
            for (var j = 0; j < list.length; j++) {
                if (list[j].id !== win.id) list[j].is_focused = false;
            }
        }
        windows = list;
    }

    function removeWindow(id) {
        windows = windows.filter(function (w) { return w.id !== id; });
    }

    function applyWindowFocus(id) {
        var list = windows.slice();
        for (var i = 0; i < list.length; i++) {
            list[i].is_focused = (list[i].id === id);
        }
        windows = list;
    }

    // WindowLayoutsChanged {changes: [[id, layout], ...]} — window_size меняется при resize/maximize.
    function applyWindowLayouts(changes) {
        if (!Array.isArray(changes)) return;
        var list = windows.slice();
        for (var c = 0; c < changes.length; c++) {
            var winId = changes[c][0];
            var layout = changes[c][1];
            for (var i = 0; i < list.length; i++) {
                if (list[i].id === winId) list[i].layout = layout;
            }
        }
        windows = list;
    }

    // --- Процессы niri ---

    // Живой поток событий. Обрыв (running → false) перезапускается через 1 с
    // (Review Focus 3): niri сам стрим не переподключает.
    Process {
        id: eventStream
        command: ["niri", "msg", "--json", "event-stream"]
        running: true
        stdout: SplitParser {
            onRead: data => root.handleEvent(data)
        }
        onRunningChanged: {
            if (!running) restartTimer.start();
        }
    }

    Timer {
        id: restartTimer
        interval: 1000
        repeat: false
        onTriggered: eventStream.running = true
    }

    // Разовые снапшоты при старте: event-stream шлёт workspaces/windows, но НЕ outputs —
    // outputs берём отсюда; workspaces/windows — гарантия начального состояния.
    Process {
        running: true
        command: ["niri", "msg", "--json", "workspaces"]
        stdout: SplitParser {
            onRead: data => {
                if (!data) return;
                root.workspaces = JSON.parse(data);
            }
        }
    }

    Process {
        running: true
        command: ["niri", "msg", "--json", "windows"]
        stdout: SplitParser {
            onRead: data => {
                if (!data) return;
                root.windows = JSON.parse(data);
            }
        }
    }

    Process {
        running: true
        command: ["niri", "msg", "--json", "outputs"]
        stdout: SplitParser {
            onRead: data => {
                if (!data) return;
                root.outputs = JSON.parse(data);
            }
        }
    }
}
