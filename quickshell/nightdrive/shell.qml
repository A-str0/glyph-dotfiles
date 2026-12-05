// Трей-меню требует QApplication, иначе QsMenuAnchor.open() падает в лог.
//@ pragma UseQApplication
import Quickshell
import Quickshell.Io
import QtQuick

import "bar" 1.0
import "launcher" 1.0
import "logic/mru.js" as MruLogic
import "services" 1.0

ShellRoot {
    id: root

    // Открыт ли лаунчер. Состояние одно на все экраны: Mod+D (IPC toggle)
    // открывает/закрывает все экземпляры, клавиатуру получает слой
    // фокусированного экрана; закрытие изнутри — сигнал closeRequested().
    property bool launcherOpen: false
    // Виньетка обоев (wallpaper-dim дергает ipc vignette on|off).
    property bool wallpaperVignette: false

    // Слайд OSD из угла островка (task 19.1 D): геометрия островка,
    // прокинутая из Frame-делегата в root (мульти-монитор не различаем —
    // островок на всех экранах одинаковый; пишут все делегаты, читают все
    // Osd). Frame в соседнем Variants — прямая ссылка на его делегат
    // невозможна (id делегата не виден из чужого делегата).
    property real islandWidth: 0
    property real islandHeight: 0

    // Mod+D and shell IPC requests open the launcher on every screen.
    signal launcherRequested(string prefill)

    // MRU лаунчера (D5): { id: { n, t } } — id приложения или строки реестра.
    // Файл XDG_STATE_HOME/nightdrive/launcher-mru.json
    // (fallback ~/.local/state/nightdrive/). Каталог FileView сам не создаёт —
    // mkdir -p процессом; СТАРТ процесса — Timer'ом: command-БИНДИНГ +
    // running: true при инициализации не запускается (probe: статический
    // литерал работает, биндинг — нет; паттерн SysInfo.qml — императивный
    // старт). Quickshell.env() для unset-переменных возвращает null —
    // значит «||», а не сравнение с "".
    readonly property string launcherMruDir:
        (Quickshell.env("XDG_STATE_HOME")
            || (Quickshell.env("HOME") + "/.local/state")) + "/nightdrive"
    readonly property string launcherMruPath: launcherMruDir + "/launcher-mru.json"
    Binding {
        target: RegistryHost
        property: "apps"
        value: DesktopEntries.applications.values.filter(entry => !entry.noDisplay)
    }

    Connections {
        target: RegistryHost
        function onAppsChanged() {
            if (root.launcherOpen) RegistryHost.refresh(RegistryHost.lastQuery);
        }
        function onRecordRequested() {
            launcherMruFile.setText(MruLogic.save(RegistryHost.mru));
        }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void {
            if (root.launcherOpen) root.launcherOpen = false;
            else root.launcherRequested("");
        }
        function open(msg: string): void {
            root.launcherRequested(msg);
        }
    }

    // Q6: XF86-цепочки binds.kdl (wpctl/brightnessctl; qs -c nightdrive ipc call
    // hud nudge <kind>) — немедленный refresh сервиса + OSD-пилюля.
    IpcHandler {
        target: "vignette"
        function set(msg: string): void {
            if (msg === "on") root.wallpaperVignette = true;
            else if (msg === "off") root.wallpaperVignette = false;
        }
    }

    IpcHandler {
        target: "hud"
        function nudge(kind: string): void {
            Hud.nudge(kind);
        }
    }

    // Каталог состояния: создаём до загрузки файла; после — (пере)читаем
    // (пусто при первом запуске — RegistryHost.mru остаётся {}). Component.onCompleted
    // под ShellRoot недоступен (quickshell: «Non-existent attached object»).
    Timer {
        interval: 1
        running: true
        repeat: false
        onTriggered: mruDirMaker.running = true
    }

    Process {
        id: mruDirMaker
        command: ["mkdir", "-p", root.launcherMruDir]
        onExited: launcherMruFile.reload()
    }

    FileView {
        id: launcherMruFile

        path: root.launcherMruPath
        // Атомарная запись: обрыв питания не оставит битый JSON.
        atomicWrites: true
        watchChanges: false
        printErrors: false
        onLoaded: {
            RegistryHost.mru = MruLogic.load(launcherMruFile.text());
            if (root.launcherOpen && RegistryHost.lastQuery === "") RegistryHost.refresh("");
        }
    }

    Variants {
        // По одному экземпляру рамки на каждый подключённый экран.
        model: Quickshell.screens
        Frame {
            property var modelData
            screen: modelData
            vignetteDim: root.wallpaperVignette
            // Geometry → root: биндинги уже живые в Frame (island.width);
            // Component.onCompleted для первичной инициализации (changed
            // сработает и без него, но только при первом раскладе).
            onIslandWidthChanged: root.islandWidth = islandWidth
            onIslandHeightChanged: root.islandHeight = islandHeight
            Component.onCompleted: {
                root.islandWidth = islandWidth;
                root.islandHeight = islandHeight;
            }
        }
    }

    Variants {
        // Q6: OSD-пилюля по экрану (PanelWindow — не ребёнок Frame); показ по
        // Hud.osdSignal, каждый экземпляр слушает сам.
        model: Quickshell.screens
        Osd {
            property var modelData
            screen: modelData
            islandWidth: root.islandWidth
            islandHeight: root.islandHeight
        }
    }

    Variants {
        // Лаунчер на каждом экране (визуально — на фокусированном).
        model: Quickshell.screens
        Launcher {
            id: launcherInstance

            property var modelData
            screen: modelData
            opened: root.launcherOpen
            onOpenRequested: root.launcherOpen = true
            onCloseRequested: root.launcherOpen = false

            Connections {
                target: root
                function onLauncherRequested(prefill) { launcherInstance.open(prefill); }
            }
        }
    }
}
