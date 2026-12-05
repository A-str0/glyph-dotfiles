pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "../logic/registry.js" as RegistryLogic
import "../logic/config.js" as ConfigLogic

// Настраиваемые команды лаунчера (спека
// docs/superpowers/specs/2026-12-04-commands-config-notifs-design.md).
// Единственный источник merged-реестра: встроенный RegistryLogic.REGISTRY +
// ~/.config/quickshell/nightdrive/commands.toml (TOML → python3 tomllib →
// JSON → ConfigLogic.mergeRegistry).
//
// Загрузка: файла нет → встроенные без ошибки; битый TOML/JSON → lastError,
// команды/aliases остаются прежними (шелл не должен терять лаунчер из-за
// опечатки в конфиге). watchChanges → правка файла перечитывается на лету.
//
// Почему python, а не QML: в Quickshell нет TOML-парсера, а PyYAML в системе
// отсутствует (томи же). tomllib — stdlib с Python 3.11+; конфиг — данные,
// исполняемого кода из него не запускаем (shell-строки уходят в sh только
// по явному exec, это осознанный контракт commands.toml).
Item {
    id: root

    readonly property string filePath: Quickshell.env("HOME") + "/.config/quickshell/nightdrive/commands.toml"

    // merged-реестр: [{verb, name, icon, hint, args, keywords, params, exec,
    // keepOpen, status, run}] — форма Command из logic/config.js.
    property var commands: RegistryLogic.REGISTRY
    // Глагольные алиасы {alias: verb}; алиасы-запуски уже внутри commands.
    property var aliases: ({})
    // Ошибки последнего merge (каждая — строка для статуса/отладки).
    property var errors: []
    // Ошибка загрузки файла (нет файла — не ошибка).
    property string lastError: ""
    // true после первой попытки загрузки (нет файла → тоже true).
    property bool ready: false

    // reload(): перечитать файл (Component.onCompleted + FileView + hot-reload).
    function reload() {
        if (loadProc.running) return;
        loadProc.command = [
            "python3", "-c",
            "import tomllib,json,sys,os; p=sys.argv[1]; print(json.dumps(tomllib.load(open(p,'rb'))) if os.path.exists(p) else '{}')",
            root.filePath,
        ];
        loadProc.running = true;
    }

    // applyConfig(cfg): merge с встроенными и публикация результата.
    function applyConfig(cfg) {
        const r = ConfigLogic.mergeRegistry(RegistryLogic.REGISTRY, cfg);
        root.commands = r.commands;
        root.aliases = r.aliases;
        root.errors = r.errors;
        root.ready = true;
    }

    // fail(msg): битый файл — статус, конфигурация не меняется (ready=true:
    // первая же загрузка определяется как «встроенные + ошибка»).
    function fail(msg) {
        root.ready = true;
        root.lastError = typeof msg === "string" && msg.trim() !== "" ? msg.trim() : "ошибка загрузки commands.toml";
    }

    FileView {
        id: view
        path: root.filePath
        watchChanges: true

        onLoaded: root.reload()
        onFileChanged: root.reload()
        onLoadFailed: function(error) {
            // Файла нет — штатный режим «только встроенные».
            if (error === FileViewError.FileNotFound) {
                root.lastError = "";
                root.applyConfig(null);
            }
        }
    }

    Process {
        id: loadProc

        stdout: StdioCollector { id: loadOut }
        stderr: StdioCollector { id: loadErr }

        onRunningChanged: {
            if (running) return;
            const out = loadOut.text || "";
            const err = loadErr.text || "";
            if (out.trim() === "") {
                // Python не выполнился/упал: stderr — в статус.
                if (err.trim() !== "") root.fail(err);
                else root.applyConfig(null);
                return;
            }
            let cfg;
            try {
                cfg = JSON.parse(out);
            } catch (e) {
                root.fail("JSON: " + e);
                return;
            }
            root.lastError = "";
            root.applyConfig(cfg);
        }
    }

    Component.onCompleted: root.reload()
}
