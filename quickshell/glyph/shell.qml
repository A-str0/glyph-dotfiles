// Трей-меню требует QApplication, иначе QsMenuAnchor.open() падает в лог.
//@ pragma UseQApplication
import Quickshell
import Quickshell.Io
import QtQuick

import "bar" 1.0
import "launcher" 1.0
import "logic/mru.js" as MruLogic
import "logic/screen-state.js" as ScreenState
import "services" 1.0

ShellRoot {
    id: root

    // Открыт ли лаунчер. Состояние одно на все экраны: Mod+D (IPC toggle)
    // открывает/закрывает все экземпляры, клавиатуру получает слой
    // фокусированного экрана; закрытие изнутри — сигнал closeRequested().
    property bool launcherOpen: false
    // Виньетка обоев (wallpaper-dim дергает ipc vignette on|off).
    property bool wallpaperVignette: false
    // Output selected from Niri's focused workspace before opening; this picks
    // the island whose contents are replaced by the launcher.
    property string launcherScreenName: ""
    // Геометрия островков хранится отдельно по экрану: активный launcher может
    // схлопнуть только свой островок, пока другие остаются раскрытыми.
    property var islandGeometryByScreen: ({})
    // The launcher subtracts the frame's actual battery hover target from its
    // input mask, so this stays correct across PowerGlyph layout variants.
    property var batteryHitGeometryByScreen: ({})

    function setIslandGeometry(screenName, width, height) {
        const geometries = Object.assign({}, root.islandGeometryByScreen);
        geometries[screenName] = { width: width, height: height };
        root.islandGeometryByScreen = geometries;
    }

    function islandGeometryForScreen(screenName) {
        return root.islandGeometryByScreen[screenName] || ({ width: 0, height: 0 });
    }

    function setBatteryHitGeometry(screenName, geometry) {
        const geometries = Object.assign({}, root.batteryHitGeometryByScreen);
        geometries[screenName] = {
            x: geometry.x,
            y: geometry.y,
            width: geometry.width,
            height: geometry.height,
        };
        root.batteryHitGeometryByScreen = geometries;
    }

    function batteryHitGeometryForScreen(screenName) {
        return root.batteryHitGeometryByScreen[screenName]
            || ({ x: 0, y: 0, width: 0, height: 0 });
    }

    function reconcileScreenState() {
        const screenNames = [];
        for (let index = 0; index < Quickshell.screens.length; index++)
            screenNames.push(Quickshell.screens[index].name);
        const reconciled = ScreenState.reconcileScreens(screenNames,
            root.launcherScreenName, root.islandGeometryByScreen,
            root.batteryHitGeometryByScreen);
        const selectionChanged = reconciled.launcherScreenName !== root.launcherScreenName;
        root.islandGeometryByScreen = reconciled.islandGeometryByScreen;
        root.batteryHitGeometryByScreen = reconciled.batteryHitGeometryByScreen;
        if (!selectionChanged) return;

        root.launcherScreenName = reconciled.launcherScreenName;
        if (root.launcherOpen && root.launcherScreenName !== "")
            root.launcherFocusRequested(root.launcherScreenName);
    }

    // Слайд OSD из угла островка (task 19.1 D): геометрия островка,
    // прокинутая из Frame-делегата в root (мульти-монитор не различаем —
    // островок на всех экранах одинаковый; пишут все делегаты, читают все
    // Osd). Frame в соседнем Variants — прямая ссылка на его делегат
    // невозможна (id делегата не виден из чужого делегата).
    property real islandWidth: 0
    property real islandHeight: 0

    // Resolve the compositor-focused output before opening any launcher surface.
    // If Niri state is unavailable, screen-state chooses the stable name-sorted fallback.
    function openLauncher(prefill) {
        const screenNames = [];
        for (let index = 0; index < Quickshell.screens.length; index++)
            screenNames.push(Quickshell.screens[index].name);
        root.launcherScreenName = ScreenState.selectLauncherScreen(
            screenNames, Niri.focusedOutputName);
        root.launcherRequested(prefill);
    }

    signal launcherRequested(string prefill)
    signal launcherFocusRequested(string screenName)

    Connections {
        target: Quickshell
        function onScreensChanged() { root.reconcileScreenState(); }
    }

    // MRU лаунчера (D5): { id: { n, t } } — id приложения или строки реестра.
    // Файл XDG_STATE_HOME/glyph/launcher-mru.json
    // (fallback ~/.local/state/glyph/). Каталог FileView сам не создаёт —
    // mkdir -p процессом; СТАРТ процесса — Timer'ом: command-БИНДИНГ +
    // running: true при инициализации не запускается (probe: статический
    // литерал работает, биндинг — нет; паттерн SysInfo.qml — императивный
    // старт). Quickshell.env() для unset-переменных возвращает null —
    // значит «||», а не сравнение с "".
    readonly property string launcherMruDir:
        (Quickshell.env("XDG_STATE_HOME")
            || (Quickshell.env("HOME") + "/.local/state")) + "/glyph"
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
            else root.openLauncher("");
        }
        function open(msg: string): void {
            root.openLauncher(msg);
        }
    }

    // Q6: XF86-цепочки binds.kdl (wpctl/brightnessctl; qs -c glyph ipc call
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
            launcherActive: root.launcherScreenName === modelData.name
            // Geometry → root: биндинги уже живые в Frame (island.width);
            // global dimensions still serve the existing OSD, while the map
            // preserves exact geometry for each screen's launcher.
            onIslandWidthChanged: {
                root.islandWidth = islandWidth;
                root.setIslandGeometry(modelData.name, islandWidth, islandHeight);
            }
            onIslandHeightChanged: {
                root.islandHeight = islandHeight;
                root.setIslandGeometry(modelData.name, islandWidth, islandHeight);
            }
            onBatteryHitGeometryChanged:
                root.setBatteryHitGeometry(modelData.name, batteryHitGeometry);
            Component.onCompleted: {
                root.islandWidth = islandWidth;
                root.islandHeight = islandHeight;
                root.setIslandGeometry(modelData.name, islandWidth, islandHeight);
                root.setBatteryHitGeometry(modelData.name, batteryHitGeometry);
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
            islandWidth: root.islandGeometryForScreen(modelData.name).width
            islandHeight: root.islandGeometryForScreen(modelData.name).height
            batteryHitGeometry: root.batteryHitGeometryForScreen(modelData.name)
            displaySelectionResolved: root.launcherScreenName !== ""
            displaysLauncher: root.launcherScreenName === modelData.name
            onOpenRequested: root.launcherOpen = true
            onCloseRequested: root.launcherOpen = false
            onPresentingChanged: {
                if (!presenting && screen && root.launcherScreenName === screen.name)
                    root.launcherScreenName = "";
            }

            Connections {
                target: root
                function onLauncherRequested(prefill) {
                    if (launcherInstance.displaysLauncher) launcherInstance.open(prefill);
                }
                function onLauncherFocusRequested(screenName) {
                    if (launcherInstance.opened && launcherInstance.screen
                        && launcherInstance.screen.name === screenName)
                        launcherInstance.focusLauncherInput();
                }
            }
        }
    }
}
