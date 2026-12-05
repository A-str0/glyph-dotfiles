pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "../logic/launcher.js" as LauncherLogic
import "../logic/registry.js" as RegistryLogic
import "../logic/fuzzy.js" as FuzzyLogic
import "../logic/mru.js" as MruLogic
import "../logic/exec.js" as ExecLogic
import "../logic/config.js" as ConfigLogic
import "../logic/desktop-entries.js" as DesktopEntriesLogic

// Хук между QML-лаунчером и логикой строк (план 2026-12-01-launcher-cmdline,
// Task 3): deps-сборка для LauncherLogic.buildRows + выполнение run + MRU +
// статус/OSD-политика. Паттерн Wall.qml: Item-синглтон, Process + таймауты.
//
// Consumes: LauncherLogic.buildRows (Task 2, run:null во всех строках —
// привязку поведения делает этот синглтон по паре id/kind); сервисы
// Wall/Net/Bt/Notifs/Hud; MruLogic/FuzzyLogic/ExecLogic. Имя BT-синглтона —
// Bt (services/qmldir), не BT.
//
// Produces: property var rows; refresh(query); activate(row);
// signal statusChanged(string) — статус-строка под полем (T4); signal
// closeRequested() — лаунчер подпишется в T4; signal recordRequested(string id)
// — MRU-запись наружу владельцу файла (shell.qml пишет MruLogic.save в
// launcher-mru.json); property var mru — таблица {id:{n,t}} (прокидывается
// из shell.qml).
//
// deps.apps — приложения DesktopEntries.applications; прокидывает shell.qml
// (Binding on apps, onAppsChanged → refresh при открытом лаунчере).
//
// Политика (дизайн 2026-12-01-launcher-cmdline):
//   мгновенные глаголы (vol/bright/lock/exit/shot/notifclear) → closeRequested
//     + Hud.nudge; асинхронные (wp/wifi/bt) → статус через statusChanged,
//     лаунчер остаётся открыт; app-run → execute() + closeRequested.
//   Hud.nudge зовётся ТОЛЬКО с kind из контракта logic/osd.js
//     (volume|mute|mic|brightness): vol → volume (mute-арг → mute), bright →
//     brightness; остальным мгновенным глаголам пилюли в OSD-контракте нет
//     (isKnown → null), лишний nudge дал бы пустой Audio.refresh.
//   MRU: record(id) на каждом activate (id = row.id: verb / verb:argsText /
//   app.id). Плюс verb-корень для полных id (финальное ревью п.2):
//   «vol:40» поднимает и «vol», иначе пустой ввод (сортирующий по голым
//   id) не видит использований. Namespace общий для verb-id и app.id —
//   коллизии теоретически возможны, диспозиция контроллера: оставить как
//   есть (паттерн старого мира).
//   Сканы: buildRows никогда не сканирует — refresh() дёргает скан при
//     args-режиме wifi/bt/wp; done-latch сбрасывается при уходе из режима
//     (be9dca4: повторный вход перечитывает, список живёт внутри режима),
//     busy-гвард исключает наложение; заглушки-строки имеют id
//     «wifi:__scan__»/«bt:__scan__» (commit 7363624: не коллидируют с сетью
//     «scan»), activate по ним перезапускает скан явно. Повторный скан не
//     зацикливается: успешное завершение ставит *ScanDone/wallsFetched —
//     пустой результат терминален до выхода из args-режима, явный Enter на
//     «сканирую…» ретраит.
Item {
    id: root

    // Текущие строки результата (LauncherLogic.buildRows от последнего query).
    property var rows: []
    // Приложения для deps.apps: DesktopEntries.applications прокидывает
    // shell.qml (Binding); runApp ищет entry здесь по id.
    property var apps: []
    // MRU-таблица {id:{n,t}}; источник истины по файлу — владелец FileView
    // (shell.qml), сюда приходит через T4-проводку.
    property var mru: ({})
    // Кэш последнего wifi-скана в формате deps.wifi ({name,...}) — Net отдаёт
    // сети колбэком (networks(cb)), списка-свойства у него нет.
    property var wifiList: []
    // Последний refresh-запрос: скан-колбэки пересобирают строки по нему.
    property string lastQuery: ""
    // T5: сеть, для которой открыто поле пароля ("" — режим выключен).
    // Лаунчер спрашивает пароль по signal passwordRequested, шлёт его в
    // connectWifiPassword; ошибка iwctl возвращается в wifiPasswordError.
    property string pendingWifiSsid: ""

    // Скан-latch'и: busy — запрос в полёте, done — успешное завершение
    // (терминал до выхода из args-режима; сброс — при уходе из режима,
    // повторный вход перечитывает — be9dca4/финальное ревью п.5).
    property bool wifiScanBusy: false
    property bool wifiScanDone: false
    property bool btScanBusy: false
    property bool btScanDone: false
    property bool wallsBusy: false
    property bool wallsFetched: false

    // OSD-kind, который покажут после выхода volProc (set → volume, mute → mute).
    property string volOsd: "volume"
    property bool volPending: false
    property bool brightPending: false

    // OSD-kinds logic/osd.js (KINDS): единственные имена, которые Hud.nudge
    // превращает в пилюлю.
    readonly property var osdKinds: ["volume", "mute", "mic", "brightness"]

    signal statusChanged(string status)
    signal closeRequested()
    // T5: пароль Wi-Fi. passwordRequested — показать поле; wifiPasswordError
    // — неверный пароль/ошибка iwctl (поле остаётся), wifiPasswordDone —
    // подключились (поле закрывается).
    signal passwordRequested(string ssid)
    signal wifiPasswordError(string ssid, string message)
    signal wifiPasswordDone(string ssid)
    signal recordRequested(string id)

    // refresh(query): пересобрать rows под ввод; в args-режимах wifi/bt/wp
    // с пустым списком — запустить скан (его результат → refresh(lastQuery)).
    function refresh(query) {
        lastQuery = typeof query === "string" ? query : "";
        rows = LauncherLogic.buildRows(lastQuery, deps());
        maybeScan(parseWithConfig(lastQuery));
    }

    // parseWithConfig(query): парсер с merged-реестром и алиасами
    // commands.toml (без opts — встроенный REGISTRY, алиасы не видны).
    function parseWithConfig(query) {
        return RegistryLogic.parseQuery(query, { commands: Commands.commands, aliases: Commands.aliases });
    }

    // findCommand(verb): запись merged-реестра по глаголу.
    function findCommand(verb) {
        const list = Array.isArray(Commands.commands) ? Commands.commands : [];
        for (const item of list) if (item !== null && typeof item === "object" && item.verb === verb) return item;
        return null;
    }

    // activate(row): MRU-запись + выполнение поведения строки. Строки
    // идентифицируют себя парой id/kind (run:null из Task 2).
    function activate(row) {
        if (row === null || typeof row !== "object") return;
        const id = typeof row.id === "string" ? row.id : "";
        if (id === "") return;
        record(id);

        if (row.kind === "app") {
            runApp(id);
            return;
        }
        const sep = id.indexOf(":");
        const verb = sep === -1 ? id : id.slice(0, sep);
        // Финальное ревью п.2: полные id («vol:40», «wp:/путь», «bt:off»)
        // поднимают и verb-корень — пустой ввод сортирует по голым id.
        if (sep !== -1 && verb !== "") record(verb);
        const argsText = sep === -1 ? "" : id.slice(sep + 1);
        const ctx = makeCtx();
        // commands.toml: exec перекрывает нативную реализацию глагола —
        // проверка ДО switch, иначе override просто не сработал бы.
        const custom = findCommand(verb);
        if (custom !== null && typeof custom.exec === "string" && custom.exec !== "") {
            runExec(custom, argsText, ctx);
            return;
        }
        switch (verb) {
            case "vol": runVol(argsText, ctx); break;
            case "bright": runBright(argsText, ctx); break;
            case "wp": runWp(argsText, ctx); break;
            case "wifi": runWifi(argsText, ctx); break;
            case "bt": runBt(argsText, ctx); break;
            case "shot": runShot(argsText, ctx); break;
            case "lock": runLock(ctx); break;
            case "exit": runExit(ctx); break;
            case "notifclear": runNotifclear(ctx); break;
            default: ctx.keepStatus("нет команды: " + verb); break;
        }
    }

    // runExec(command, argsText, ctx): произвольная команда через sh -c.
    // Плейсхолдеры — ConfigLogic.substitute ({{arg}}/{{args}}/{{query}}/
    // {{1}}..{{9}}); значения сырым текстом — экранирование на авторе.
    function runExec(command, argsText, ctx) {
        const line = ConfigLogic.substitute(command.exec, {
            arg: argsText,
            args: argsText,
            query: lastQuery,
        });
        Quickshell.execDetached(["sh", "-c", line]);
        if (command.keepOpen) ctx.keepStatus(command.status !== "" ? command.status : "запущено: " + line);
        else ctx.close();
    }

    // record(id): MRU на каждом activate. Иммутабельно (MruLogic.record) —
    // биндинги сортировки видят замену таблицы; наружу — signal для записи
    // в launcher-mru.json владельцем файла.
    function record(id) {
        if (typeof id !== "string" || id === "") return;
        mru = MruLogic.record(mru, id, Date.now());
        recordRequested(id);
    }

    // deps(): DI-сборка для buildRows. netScan/btScan — по контракту deps
    // (normalizeDeps ждёт функции); сам buildRows их не вызывает — сканы
    // запускает refresh/activate, см. шапку.
    function deps() {
        return {
            apps: apps,
            walls: Wall.walls,
            wifi: wifiList,
            bt: Bt.devices,
            mru: mru,
            wallThumb: true,
            netScan: startWifiScan,
            btScan: startBtScan,
            REGISTRY: RegistryLogic.REGISTRY,
            commands: Commands.commands,
            parseQuery: parseWithConfig,
            score: FuzzyLogic.score,
            sortList: MruLogic.sortList,
        };
    }

    // maybeScan(parsed): сканы/листы по входу в args-режим. Уход из режима
    // сбрасывает done-latch — повторный вход перезапрашивает данные
    // (refresh при каждом входе в args-режим wifi/bt/wp).
    function maybeScan(parsed) {
        if (parsed === null || typeof parsed !== "object" || parsed.mode !== "verb") {
            wallsFetched = false;
            wifiScanDone = false;
            btScanDone = false;
            return;
        }
        if (parsed.verb !== "wp") wallsFetched = false;
        else if (parsed.argsText === "" && !wallsBusy && !wallsFetched) maybeFetchWalls();
        if (parsed.verb !== "wifi") wifiScanDone = false;
        else if (parsed.argsText === "" && !wifiScanBusy && !wifiScanDone) startWifiScan();
        if (parsed.verb !== "bt") btScanDone = false;
        else if (parsed.argsText === "" && !btScanBusy && !btScanDone) startBtScan();
    }

    // startWifiScan(): iwctl get-networks → кэш в deps-формате → refresh.
    // Ошибка (выключенный адаптер/таймаут/busy) — строкой в статус, список
    // не трогаем (следующий вход в режим ретраит).
    function startWifiScan() {
        if (wifiScanBusy) return;
        wifiScanBusy = true;
        Net.networks(function(ok, result) {
            wifiScanBusy = false;
            if (!ok) {
                statusChanged("wifi: " + result);
                return;
            }
            wifiScanDone = true;
            wifiList = (result !== null && typeof result === "object" ? result : []).map(function(n) {
                return { name: n.ssid, security: n.security, signal: n.signal, connected: n.connected };
            });
            refresh(lastQuery);
        });
    }

    // startBtScan(): перечитка bluetoothctl (Bt.refresh читает show/devices/
    // devices Connected); результат прилетает в onDevicesChanged.
    function startBtScan() {
        if (btScanBusy) return;
        btScanBusy = true;
        Bt.refresh();
    }

    // maybeFetchWalls(): Wall.list заполняет Wall.walls (сами обои сервис
    // не листает на старте). Финальное ревью п.5: без «walls.length > 0»-
    // гварда — done-latch как у wifi/bt (be9dca4): каждый вход в wp-режим
    // перечитывает каталог, список не замораживается после первого непустого
    // листинга; пустой каталог — тоже успех (Wall.qml), строки пересобираются
    // с информером wp:__empty__. Latch терминален внутри режима, иначе
    // refresh → пусто → list → loop.
    function maybeFetchWalls() {
        if (wallsBusy) return;
        wallsBusy = true;
        Wall.list(function(ok, result) {
            wallsBusy = false;
            if (!ok) {
                statusChanged("wp: " + result);
                return;
            }
            wallsFetched = true;
            refresh(lastQuery);
        });
    }

    // --- выполнение: мгновенные глаголы ---

    // runVol(argsText, ctx): wpctl set-volume/set-mute (как XF86-цепочки
    // binds.kdl и logic/edgescroll.js); close + OSD после выхода процесса —
    // Audio.refresh в nudge читает уже применённое значение.
    function runVol(argsText, ctx) {
        const arg = volumeArg(argsText);
        if (arg === null) {
            ctx.keepStatus("vol: укажите громкость (0–100, +5, -5, mute)");
            return;
        }
        if (volPending) return; // busy-guard: повторный Enter в полёт — дроп
        volOsd = arg.mute ? "mute" : "volume";
        volPending = true;
        volProc.command = arg.mute
            ? ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]
            : ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", arg.value];
        volProc.running = false;
        volProc.running = true;
    }

    // volumeArg(s): «40»/«40%» → 40%; «+5» → 5%+; «-5» → 5%-; «mute» → toggle.
    // Не число — null (строкой в статус, не в wpctl).
    function volumeArg(s) {
        let t = typeof s === "string" ? s.trim() : "";
        if (t === "") return null;
        if (t.toLowerCase() === "mute") return { mute: true, value: "toggle" };
        const v = stepArg(t);
        return v === null ? null : { mute: false, value: v };
    }

    // stepArg(s): «N»/«N%» → «N%», «+N» → «N%+», «-N» → «N%-», прочее → null.
    function stepArg(s) {
        let t = typeof s === "string" ? s.trim() : "";
        if (t === "") return null;
        t = t.replace(/%+$/, "");
        if (/^\+\d+$/.test(t)) return t.slice(1) + "%+";
        if (/^-\d+$/.test(t)) return t.slice(1) + "%-";
        if (/^\d+$/.test(t)) return t + "%";
        return null;
    }

    // runBright(argsText, ctx): brightnessctl set (может быть не установлен —
    // detached-процесс молча не стартует; подсказка — hint строки).
    function runBright(argsText, ctx) {
        const arg = stepArg(argsText);
        if (arg === null) {
            ctx.keepStatus("bright: укажите яркость (0–100, +5, -5)");
            return;
        }
        if (brightPending) return;
        brightPending = true;
        brightProc.command = ["brightnessctl", "set", arg];
        brightProc.running = false;
        brightProc.running = true;
    }

    // runShot(argsText, ctx): area/прочее → интерактивный screenshot;
    // screen/win — суффиксы niri action (screenshot-screen/-window).
    function runShot(argsText, ctx) {
        const a = typeof argsText === "string" ? argsText.trim() : "";
        const sub = a === "screen" ? "screenshot-screen" : a === "win" ? "screenshot-window" : "screenshot";
        Quickshell.execDetached(["niri", "msg", "action", sub]);
        ctx.closeWithOsd("shot");
    }

    // runLock/runExit: swaylock; niri quit --skip-confirmation (проверен).
    function runLock(ctx) {
        Quickshell.execDetached(["swaylock"]);
        ctx.closeWithOsd("lock");
    }

    function runExit(ctx) {
        Quickshell.execDetached(["niri", "msg", "action", "quit", "--skip-confirmation"]);
        ctx.closeWithOsd("exit");
    }

    function runNotifclear(ctx) {
        Notifs.dismissAll();
        ctx.closeWithOsd("notifclear");
    }

    // --- выполнение: асинхронные глаголы (лаунчер остаётся открытым) ---

    // runWp(argsText, ctx): random → Wall.next (wallpaper CLI сам рандомит);
    // имя/подстрока имени стены → резолв по списку (финальное ревью п.3:
    // «wp sunset» больше не уходит в скрипт литералом), список дозапрашивается,
    // если ещё не читался (прямой ввод без args-режима); путь (строка-вариант
    // из списка) → Wall.set как раньше; после успеха сервис сам перечитывает
    // список. «__empty__» (информер пустой папки) — no-op.
    function runWp(argsText, ctx) {
        const a = typeof argsText === "string" ? argsText.trim() : "";
        if (a === "") {
            ctx.keepStatus("wp: выберите обои или random");
            return;
        }
        if (a === "__empty__") return; // информер — не действие
        if (a === "random") {
            ctx.keepStatus("wp: выбираю случайные обои…");
            Wall.next(function(ok, msg) {
                ctx.keepStatus(ok
                    ? (msg === "ok" ? "wp: применены случайные обои" : "wp: " + msg)
                    : "wp: " + msg);
            });
            return;
        }
        // Строки-варианты несут полный путь; имена файлов «/» не содержат.
        if (a.indexOf("/") !== -1) {
            wpApply(a, a, ctx);
            return;
        }
        const hit = LauncherLogic.resolveWallName(a, Wall.walls);
        if (hit !== null) {
            wpApply(hit.path, hit.name, ctx);
            return;
        }
        if (Wall.walls.length > 0 || wallsBusy) {
            ctx.keepStatus("wp: нет обоев «" + a + "» — «/wp » покажет варианты");
            return;
        }
        // Список ещё не читался — перечитать и резолвить по свежему.
        ctx.keepStatus("wp: ищу «" + a + "»…");
        wallsBusy = true;
        Wall.list(function(ok, result) {
            wallsBusy = false;
            if (!ok) {
                ctx.keepStatus("wp: " + result);
                return;
            }
            wallsFetched = true;
            const hit = LauncherLogic.resolveWallName(a, Wall.walls);
            if (hit !== null) wpApply(hit.path, hit.name, ctx);
            else ctx.keepStatus("wp: нет обоев «" + a + "» — «/wp » покажет варианты");
        });
    }

    // wpApply(path, label, ctx): общий хвост Wall.set — статусы с тем именем,
    // которое видел юзер (у строки-варианта это путь, как раньше).
    function wpApply(path, label, ctx) {
        ctx.keepStatus("wp: применяю «" + label + "» (перегенерация палитры)…");
        Wall.set(path, function(ok, msg) {
            ctx.keepStatus(ok ? "wp: применено: " + label : "wp: " + msg);
        });
    }

    // runWifi(argsText, ctx): заглушка __scan__ → явный скан; сеть →
    // Net.connect без пароля (известная iwd-сеть подключится сохранённым
    // паролем; закрытая неизвестная вернёт ошибку iwctl строкой в статус —
    // поля пароля в v1-плане нет, gap помечен для T4/юзера).
    function runWifi(argsText, ctx) {
        const a = typeof argsText === "string" ? argsText.trim() : "";
        if (a === "") {
            ctx.keepStatus("wifi: выберите сеть");
            return;
        }
        if (a === "__scan__") {
            ctx.keepStatus("wifi: сканирую…");
            wifiScanDone = false;
            startWifiScan();
            return;
        }
        // Сначала пустой пароль: известный профиль iwd подключится сам,
        // открытая сеть тоже. Ошибка на закрытой — поле пароля (T5).
        ctx.keepStatus("wifi: подключение к «" + a + "»…");
        Net.connect(a, "", function(ok, err) {
            if (ok) {
                ctx.keepStatus("wifi: подключено к «" + a + "»");
                return;
            }
            if (wifiSecured(a)) {
                pendingWifiSsid = a;
                passwordRequested(a);
                ctx.keepStatus("wifi: «" + a + "» требует пароль");
                return;
            }
            ctx.keepStatus("wifi: " + err);
        });
    }

    // wifiSecured(ssid): сеть есть в кэше скана и она не open. Незнакомая
    // сеть (скан не делали) — считаем закрытой: пустая ошибка подключения
    // у неё тоже даст поле, а не тупик.
    function wifiSecured(ssid) {
        const net = wifiList.find(function(n) {
            return n !== null && typeof n === "object" && n.name === ssid;
        });
        return net === undefined || String(net.security).toLowerCase() !== "open";
    }

    // connectWifiPassword(ssid, pass): повторное подключение с паролем.
    // Ошибка — signal wifiPasswordError (лаунчер оставляет поле открытым и
    // показывает текст), успех — wifiPasswordDone + статус.
    function connectWifiPassword(ssid, pass) {
        if (ssid === "") return;
        pendingWifiSsid = ssid;
        statusChanged("wifi: подключение к «" + ssid + "»…");
        Net.connect(ssid, pass, function(ok, err) {
            if (ok) {
                pendingWifiSsid = "";
                wifiPasswordDone(ssid);
                statusChanged("wifi: подключено к «" + ssid + "»");
                return;
            }
            wifiPasswordError(ssid, err);
            statusChanged("wifi: " + err);
        });
    }

    // cancelWifiPassword(): выход из режима пароля (Esc/закрытие лаунчера).
    function cancelWifiPassword() {
        pendingWifiSsid = "";
    }

    // runBt(argsText, ctx): заглушка __scan__ → явная перечитка; «off» →
    // выключение адаптера (дизайн Goals «bt off», финальное ревью п.3;
    // было в старой панели 9acfbc4); устройство — toggle (connected →
    // disconnect, иначе connect).
    function runBt(argsText, ctx) {
        const a = typeof argsText === "string" ? argsText.trim() : "";
        if (a === "") {
            ctx.keepStatus("bt: выберите устройство");
            return;
        }
        if (a === "__scan__") {
            ctx.keepStatus("bt: сканирую…");
            btScanDone = false;
            startBtScan();
            return;
        }
        if (a.toLowerCase() === "off") {
            ctx.keepStatus("bt: выключаю адаптер…");
            Bt.setPower(false, function(ok, err) {
                ctx.keepStatus(ok ? "bt: адаптер выключен" : "bt: " + err);
            });
            return;
        }
        const dev = Bt.devices.find(function(d) {
            return d !== null && typeof d === "object" && d.name === a;
        });
        if (!dev) {
            ctx.keepStatus("bt: устройство не найдено — bt:__scan__ для скана");
            return;
        }
        const disconnecting = dev.connected === true;
        ctx.keepStatus((disconnecting ? "bt: отключаю «" : "bt: подключаю «") + a + "»…");
        const call = disconnecting ? Bt.disconnect : Bt.connect;
        call(dev.mac, function(ok, err) {
            ctx.keepStatus(ok
                ? (disconnecting ? "bt: отключено «" + a + "»" : "bt: подключено «" + a + "»")
                : "bt: " + err);
        });
    }

    // --- выполнение: приложения ---

    // runApp(id): DesktopEntry из deps.apps; runInTerminal — через
    // kitty (execute() игнорирует runInTerminal, API quickshell 0.3.2 —
    // паттерн прежнего Launcher.launch). Запуск закрывает лаунчер.
    function runApp(id) {
        const entry = apps.find(function(e) {
            return e !== null && typeof e === "object" && e.id === id;
        });
        // no-op: entry исчез между показом и активацией (гонка apps-changed).
        if (!entry) return;
        if (entry.runInTerminal) {
            Quickshell.execDetached(["kitty", "-e"].concat(ExecLogic.parseExec(entry.execString)));
        } else {
            entry.execute();
        }
        closeRequested();
    }

    // Resolve a desktop-file ID through the same installed DesktopEntries
    // catalogue used by the launcher; never shell out to a guessed executable.
    function runAppByDesktopId(desktopId) {
        const entry = DesktopEntriesLogic.findDesktopEntry(apps, desktopId);
        if (!entry) {
            statusChanged("app not found: " + desktopId);
            return false;
        }
        runApp(entry.id);
        return true;
    }

    // --- политика ---

    // closeWithOsd(name): closeRequested всегда; Hud.nudge — только для kind
    // из OSD-контракта (см. шапку).
    function closeWithOsd(name) {
        if (osdKinds.indexOf(name) !== -1) Hud.nudge(name);
        closeRequested();
    }

    // makeCtx(): контекст run-вызова по брифу Task 3.
    function makeCtx() {
        return {
            closeWithOsd: function(name) { root.closeWithOsd(name); },
            close: function() { root.closeRequested(); },
            keepStatus: function(msg) { root.statusChanged(msg); },
            record: function(id) { root.record(id); },
        };
    }

    // --- процессы vol/bright (паттерн Wall.qml: busy-guard + таймаут) ---

    // Зависший wpctl/brightnessctl — молча рвём; close всё равно выполняется,
    // лаунчер не должен оставаться открытым из-за подвисшего CLI.
    Timer {
        id: volTimer
        interval: 10000
        onTriggered: if (volProc.running) volProc.running = false
    }

    Timer {
        id: brightTimer
        interval: 10000
        onTriggered: if (brightProc.running) brightProc.running = false
    }

    Process {
        id: volProc
        command: []

        stdout: StdioCollector {}

        onRunningChanged: {
            if (running) {
                volTimer.restart();
                return;
            }
            volTimer.stop();
            if (!root.volPending) return;
            root.volPending = false;
            root.closeWithOsd(root.volOsd);
        }
    }

    Process {
        id: brightProc
        command: []

        stdout: StdioCollector {}

        onRunningChanged: {
            if (running) {
                brightTimer.restart();
                return;
            }
            brightTimer.stop();
            if (!root.brightPending) return;
            root.brightPending = false;
            root.closeWithOsd("brightness");
        }
    }

    // Bt.refresh завершается перечиткой devices — результат скана здесь.
    // Пустой список (bt off) тоже терминален: refresh НЕ дёргаем, иначе
    // empty-список → новый скан → loop.
    Connections {
        target: Bt

        function onDevicesChanged() {
            if (!root.btScanBusy) return;
            root.btScanBusy = false;
            root.btScanDone = true;
            if (Bt.devices.length > 0) root.refresh(root.lastQuery);
        }
    }
    // commands.toml перечитан (старт/hot-reload): строки лаунчера живут на
    // старом снимке — пересобираем; ошибка парсинга — в статус-строку.
    Connections {
        target: Commands

        function onCommandsChanged() { root.refresh(root.lastQuery); }
        function onLastErrorChanged() {
            if (Commands.lastError !== "") root.statusChanged("commands.toml: " + Commands.lastError);
        }
    }

}
