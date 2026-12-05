# Night Drive Shell Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Оболочка Quickshell для niri: рамка вокруг экрана с островком (часы/батарея → ховер-панель: трей, плеер, CPU/RAM, сеть, уведомления), кривые шкалы яркости/звука, и лаунчер на Mod+D с `/`-режимом системных команд.

**Architecture:** Один процесс `qs -c nightdrive`. Per-output `PanelWindow` (layer-shell top, click-through mask) рисует рамку/островок/шкалы; второй `PanelWindow` (overlay, keyboard-focus OnDemand) — лаунчер, открывается по IPC. Чистая логика (fuzzy, парсинг команд, Exec, /proc, niri-геометрия) — в `.js`-модулях, тестируется `node --test`. Данные — встроенные сервисы Quickshell + niri IPC event-stream + iwctl/bluetoothctl.

**Tech Stack:** Quickshell 0.3.2 (репо **extra**, `sudo pacman -S --needed quickshell` — НЕ AUR), QML/Qt6, QtQuick.Shapes, node v26 (тесты логики).

**Spec:** `docs/superpowers/specs/2026-11-30-nightdrive-shell-design.md` (читать вместе с планом).

## Global Constraints

- Палитра Night Drive: ink `#1c2333`, paper `#dce3f2`, neon `#7dcfff`, plasma `#c397f5`, ember `#ffcf6b`, grass `#7fe08c`, blood `#ff6b7f`, steel `#5b6785`.
- Рамка: layer `WlrLayer.Top`, `exclusionMode: ExclusionMode.Ignore` (гэпы 16 уже есть), толщина 7 px, внутренний радиус 12. Клики сквозь рамку везде, кроме островка.
- Рамка+островок скрываются (fade ~200 ms), когда сфокусированное окно на выходе покрывает весь выход (maximize-to-edges/fullscreen).
- Лаунчер: layer `WlrLayer.Overlay`, `WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand`, ширина 600 px; Terminal=true → `kitty -e`; редактор конфигов → `zeditor`.
- Уведомления: наш NotificationServer; mako заглушён (Task 5), конфиг mako не трогаем.
- Критичные уведомления: островок сжимается, остаётся blood-точка до dismiss.
- Шкалы display-only (без drag). Яркость слева, звук справа. Mute → шкала blood/пусто.
- CPU в покое ~0%: таймеры только при раскрытом островке (CPU 2 s); часы — `SystemClock` (без таймера).
- Новые зависимости запрещены (quickshell уже тянет всё нужное). Тесты логики: `node --test tests/`.
- Коммит после каждой задачи. Язык комментариев в коде — русский, как в конфигах niri.

## Review Focus

1. **Маска ввода при смене состояний островка** — клик мимо раскрытого островка должен доходить до окна; маска обязана следовать за анимацией размера (Task 3, 5).
2. **Шторм уведомлений** — 5 уведомлений подряд не должны дёргать островок туда-сюда; показываем последнее, остальные в историю (Task 5).
3. **Обрыв niri event-stream** (перезагрузка конфига/рестарт niri) — Process должен перезапускаться, состояние восстанавливаться (Task 2).
4. **Лаунчер: пустой запрос / нет совпадений** — Enter ничего не запускает, список пуст, без краша; Backspace на пустом `/` возвращает в поиск (Task 7, 8).
5. **iwctl/bluetoothctl ошибки** (адаптер выключен, нет устройств, таймаут) — UI показывает статус-ошибку, не виснет (Task 9).

---

### Task 1: Скелет — установка, палитра, рамка, автостарт

**Files:**
- Create: `shell.qml`, `theme/qmldir`, `theme/Theme.qml`, `bar/Frame.qml`
- Modify: `~/.config/niri/config.kdl` (добавить `spawn-at-startup "qs" "-c" "nightdrive"`)

**Interfaces:**
- Produces: singleton `Theme` (import `theme 1.0` из корня проекта): `ink, paper, neon, plasma, ember, grass, blood, steel: color`, `radius: int` (12), `frameWidth: int` (7), `animMs: int` (200).
- Produces: `bar/Frame.qml` — PanelWindow на весь экран (anchors все 4), свойство `screen` пробрасывается через `Variants { model: Quickshell.screens }` в shell.qml.

- [ ] **Step 1: Установить quickshell**

Run: `sudo pacman -S --needed quickshell` → `qs --version` печатает 0.3.2.

- [ ] **Step 2: Theme singleton**

`theme/Theme.qml`: `pragma Singleton; import QtQuick; QtObject { property color ink: "#1c2333" ... }` — все 8 цветов + radius/frameWidth/animMs из Global Constraints. `theme/qmldir`: `singleton Theme 1.0 Theme.qml`.

- [ ] **Step 3: Рамка**

`bar/Frame.qml`: `PanelWindow { anchors { top/bottom/left/right: true }; exclusionMode: ExclusionMode.Ignore; WlrLayershell.layer: WlrLayer.Top; WlrLayershell.namespace: "nightdrive-frame"; color: "transparent"; mask: Region {} }`.
Рамка — 4 Rectangle по краям (толщина Theme.frameWidth, цвет ink) + скруглённые внутренние углы: проще всего один `Shape` с `PathRectangle`-контуром (внешний прямоугольник экрана минус внутренний со скруглением 12) либо Canvas — выбирает исполнитель; requirement: внутренние углы радиусом 12, снаружи рамка уходит за край.
`mask: Region {}` — пустая Region = всё click-through (проверить в docs Region: пустой item).

- [ ] **Step 4: shell.qml + автостарт**

`shell.qml`: `ShellRoot { Variants { model: Quickshell.screens; Frame { property var modelData; screen: modelData } } }`. В `~/.config/niri/config.kdl` добавить spawn-at-startup.

- [ ] **Step 5: Smoke**

Run: `qs -c nightdrive > /tmp/qs.log 2>&1 & sleep 3; grep -ci error /tmp/qs.log; kill %1`
Expected: 0 ошибок; визуально рамка по краям экрана; клик по рамке доходит до окна/пустого места (проверить руками).

- [ ] **Step 6: Commit**

`git add -A && git commit -m "feat: frame skeleton, theme, autostart"` (niri-конфиг коммитится отдельно, если под git; иначе просто сохранить).

---

### Task 2: Niri-сервис — рабочие столы, скрытие рамки

**Files:**
- Create: `services/qmldir`, `services/Niri.qml`, `logic/niri.js`, `bar/WorkspaceDots.qml`, `tests/niri.test.js`
- Modify: `bar/Frame.qml` (fade по `Niri.frameHidden(screen.name)`), `shell.qml`

**Interfaces:**
- Consumes: `Theme`.
- Produces: singleton `Niri`: `property var workspaces: []` (JSON niri), `property var windows: []`, `property var outputs: ({})`, `function frameHidden(outputName: string): bool`, `function workspacesFor(outputName: string): var` (отсортированы по idx).
- Produces: `logic/niri.js`: `coversOutput(win, logical) -> bool` — `win.is_focused && win.window_size[0] >= logical.width && win.window_size[1] >= logical.height`.

- [ ] **Step 1: Failing test**

`tests/niri.test.js` (node --test): coversOutput true для `{is_focused:true, window_size:[1920,1200]}` vs `{width:1920,height:1200}`; false для не-фокуса, для `[1792,1168]`, для null win.

- [ ] **Step 2: Run** `node --test tests/niri.test.js` → FAIL (модуля нет).

- [ ] **Step 3: Реализовать `logic/niri.js`** (чистая функция, export через `.pragma library` не нужен — node-совместимый CommonJS + QML import работает через `.import`? Нет: использовать паттерн «QML library js»: файл без pragma, функции не используют this; node-тест подключает через `require` после `module.exports` в конце файла, guarded: `if (typeof module !== "undefined") module.exports = {...}`).

- [ ] **Step 4: Run** `node --test tests/niri.test.js` → PASS.

- [ ] **Step 5: Niri.qml**

`pragma Singleton`. `Process` (Quickshell.Io): `command: ["niri","msg","--json","event-stream"]`, `running: true`; stdout по строкам → JSON.parse; события `WorkspacesChanged`, `WindowsChanged`, `WindowOpenedOrChanged`, `WindowClosed`, `WorkspaceActivated`, `OutputsChanged` → обновлять соответствующие свойства (полный снапшот при старте: `niri msg --json workspaces/windows/outputs` тремя разовыми Process). При `running` стал false (обрыв) — Timer 1 s перезапускает (Review Focus 3). `frameHidden(name)`: найти focused win на активном workspace этого output → `coversOutput(win, outputs[name].logical)`.

- [ ] **Step 6: WorkspaceDots + fade**

`bar/WorkspaceDots.qml`: Row точек (6 px, steel; активный — neon; urgent — blood) по центру нижней рамки, модель `Niri.workspacesFor(screen.name)`. В Frame: `opacity: Niri.frameHidden(screen.name) ? 0 : 1` + `Behavior on opacity { NumberAnimation { duration: Theme.animMs } }`; `visible: opacity > 0`.

- [ ] **Step 7: Smoke + проверка скрытия**

qs запущен; `niri msg action maximize-window-to-edges` на фокусном окне → рамка исчезла; повтор → вернулась. Точки внизу показывают 3 workspace, активная neon. Обрыв стрима: `pkill -f 'niri msg --json event-stream'` → через ≤1 s точки снова живые (сменить workspace — точки обновляются).

- [ ] **Step 8: Commit** `feat: niri service, workspace dots, frame hide`

---

### Task 3: Островок — свёрнутый вид и ховер-раскрытие

**Files:**
- Create: `bar/Island.qml`, `bar/IslandPanel.qml` (заглушка-контейнер)
- Modify: `bar/Frame.qml` (островок сверху по центру, маска следует за ним)

**Interfaces:**
- Consumes: `Theme`, `Niri`.
- Produces: `Island.qml` свойства: `state: "collapsed"|"expanded"|"notification"` (строки), `expanded: bool` (hover), `criticalCount: int` (пока всегда 0, заполнит Task 5); сигнал `islandRectChanged()` не нужен — Frame читает `island.width/height` напрямую.
- Produces: `IslandPanel.qml`: `Column`-контейнер с секциями; свойства-заглушки `playerSection, traySection...` добавят Task 4/5.

- [ ] **Step 1: Island collapsed**

Пилюля по центру верхнего края, высота = верхняя рамка + 18 px свисания, скругление radius. Содержимое: `SystemClock { precision: SystemClock.Minutes }` (Quickshell) → `Text hh:mm` + батарея `UPower.displayDevice.percentage` (Quickshell.Services.UPower, 0..1 → %), иконка/цвет: charging → grass, <20% → blood. Ширина по содержимому + padding 12.

- [ ] **Step 2: Ховер-раскрытие**

`HoverHandler { id: hover }` на островке; `expanded: hover.hovered` с задержкой схлопывания 300 ms (Timer, чтобы курсор мог переехать в панель). Раскрытие: островок растёт вниз в панель ~360×300 px (`IslandPanel` пока пустой Rectangle ink). `Behavior on width/height { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }`.

- [ ] **Step 3: Маска**

Frame: `mask: Region { item: islandHitArea }` где islandHitArea — невидимый Item, повторяющий геометрию островка (привязки width/height к island). Проверить: клик по панели не проваливается, клик в 10 px от панели — доходит до окна (Review Focus 1).

- [ ] **Step 4: Smoke**

qs: островок показывает реальное время и % батареи; ховер раскрывает пустую панель плавно; увод мыши схлопывает; клики мимо островка проходят.

- [ ] **Step 5: Commit** `feat: island collapsed + hover expand`

---

### Task 4: Панель — трей, плеер, CPU/RAM, сеть

**Files:**
- Create: `services/SysInfo.qml`, `services/Net.qml`, `logic/sysinfo.js`, `tests/sysinfo.test.js`, `bar/sections/TraySection.qml`, `bar/sections/PlayerSection.qml`, `bar/sections/StatsSection.qml`, `bar/sections/NetSection.qml`
- Modify: `bar/IslandPanel.qml`

**Interfaces:**
- Consumes: `Theme`, `Island.expanded`.
- Produces: `logic/sysinfo.js`: `cpuPercent(prevStat: string, curStat: string): real` (по первой строке /proc/stat, delta idle/total), `memPercent(meminfoText: string): real` (MemTotal, MemAvailable).
- Produces: singleton `SysInfo`: `cpu: real`, `mem: real`, `active: bool` (из shell.qml = island.expanded); Timer 2 s `running: active`, читает /proc через FileView (Quickshell.Io).
- Produces: singleton `Net`: `ssid: string`, `state: string` ("connected"/"disconnected"/"off"), `function refresh()`, `function setPower(on: bool)`, `function networks(cb)` и `function connect(ssid, pass, cb)` (реализация в Task 9). Реализация: Process `iwctl station wlan0 show` (парсить `State`, `Connected network`), адаптер `iwctl adapter phy0 power on|off`.

- [ ] **Step 1: Failing tests**

`tests/sysinfo.test.js`: cpuPercent на двух фикстурах /proc/stat с известной дельтой (напр. idle +300, total +400 → 25%); memPercent на фикстуре MemTotal 16000000, MemAvailable 8000000 → 50.

- [ ] **Step 2: Run → FAIL. Step 3: реализовать sysinfo.js. Step 4: Run → PASS.**

- [ ] **Step 5: Секции панели**

- TraySection: `SystemTray.items` (Quickshell.Services.SystemTray), иконки 16 px, ЛКМ `item.activate()`, ПКМ — меню через `QsMenuOpener` + `QsMenuAnchor` (имена сверить с docs установленной версии).
- PlayerSection: `Mpris.players` (Quickshell.Services.Mpris), первый играющий; обложка `artUrl` 48 px, `trackTitle`/`trackArtist`, кнопки prev/playPause/next; нет плеера → секция скрыта.
- StatsSection: два бара CPU/RAM (SysInfo.cpu/mem), цвет neon, >80% ember, >95% blood.
- NetSection: `Net.state` + ssid; иконка-цвет: connected grass, disconnected ember, off steel.

- [ ] **Step 6: Smoke**

Раскрыть островок: видны трей-иконки (запустить что-то с треем), плеер (запустить музыку), CPU/RAM двигаются, ssid = Xiaomi_83FC (текущая сеть). Закрыть островок → `top` показывает qs ~0% CPU.

- [ ] **Step 7: Commit** `feat: island panel — tray, player, stats, net`

---

### Task 5: Уведомления — сервер, поведение островка, история

**Files:**
- Create: `services/Notifs.qml`, `bar/sections/NotifSection.qml`
- Modify: `bar/Island.qml` (состояние notification + blood-точка), `shell.qml`
- System: `systemctl --user mask mako.service`, `~/.local/share/dbus-1/services/fr.emersion.mako.service`

**Interfaces:**
- Consumes: `Island.state`, `Theme`.
- Produces: singleton `Notifs`: `history: var` (массив, максимум 50), `criticalCount: int`, `function dismiss(id)`, `function invokeDefault(id)`; сигнал `incoming(notification)`.
- Produces: Island состояние `"notification"`: показывает summary + appName текущей уведы 4 s, затем возврат в collapsed (или expanded если hover).

- [ ] **Step 1: Заглушить mako**

`systemctl --user mask mako.service`; создать `~/.local/share/dbus-1/services/fr.emersion.mako.service`:
```ini
[D-BUS Service]
Name=org.freedesktop.Notifications
Exec=/usr/bin/true
```
(user-каталог приоритетнее /usr/share; mako больше не активируется).

- [ ] **Step 2: NotificationServer**

`services/Notifs.qml`: `NotificationServer { bodySupported: true; actionsSupported: true; persistenceSupported: true; onNotification: n => { n.tracked = true; ... } }`. Incoming → history.unshift (cap 50), если `n.urgency === NotificationUrgency.Critical` → criticalCount++ (при dismiss/close --). Шторм: если состояние notification уже активно — заменить показываемую уведу на новую, таймер 4 s перезапустить, не дёргать размер (Review Focus 2).

- [ ] **Step 3: Island notification-состояние**

Свёрнутый островок расширяется до строки `appName · summary` (ellipsis), через 4 s сжимается. Critical: после сжатия на островке blood-точка (6 px) пока criticalCount > 0. Клик по свёрнутому островку → раскрытие панели с NotifSection.

- [ ] **Step 4: NotifSection**

Список history: appName, summary, body (1 строка), крестик dismiss; клик по строке → `invokeDefault` (notification.actions / default action) и dismiss. Critical-строки подсвечены blood.

- [ ] **Step 5: Smoke**

`notify-send "Test" "hello"` → островок показал и сжался. `notify-send -u critical "Crit" "x"` → blood-точка осталась; клик → история → dismiss → точка ушла. 5 быстрых notify-send → островок не дёргается, в истории 5. `pgrep mako` → пусто.

- [ ] **Step 6: Commit** `feat: notification server, island states, history`

---

### Task 6: Кривые шкалы яркости и звука

**Files:**
- Create: `bar/SideScale.qml`, `services/Backlight.qml`
- Modify: `bar/Frame.qml`

**Interfaces:**
- Consumes: `Theme`, `Niri.frameHidden`.
- Produces: `SideScale.qml`: `side: "left"|"right"`, `value: real` (0..1), `muted: bool`, `active: bool` (недавно менялось). Дуга ~40% высоты экрана по центру боковой рамки, повторяет скругление углов рамки (QtQuick.Shapes PathLine/PathArc по контуру рамки, толщина 3 px внутри рамки).
- Produces: singleton `Backlight`: `value: real` — FileView watchChanges на `/sys/class/backlight/amdgpu_bl1/brightness` и `max_brightness`.

- [ ] **Step 1: Backlight + звук**

Backlight.qml как выше. Звук: `Pipewire.defaultAudioSink` (Quickshell.Services.Pipewire): `.audio.volume` (0..1), `.audio.muted`.

- [ ] **Step 2: SideScale**

Заполнение: фон-дуга steel (тускло), поверх дуга значения neon (звук) / ember (яркость), длина по value. `active` (изменение value, таймер 2 s) → яркость 1.0, иначе 0.35. Muted → дуга blood, заполнение 0. Анимация длины ~150 ms.

- [ ] **Step 3: Разместить в Frame**

Левая шкала — Backlight.value, правая — громкость. Скрываются вместе с рамкой (наследуют opacity Frame).

- [ ] **Step 4: Smoke**

XF86MonBrightnessUp/Down → левая дуга двигается и тускнеет через 2 s; XF86AudioRaiseVolume/Lower → правая; XF86AudioMute → правая blood/пусто.

- [ ] **Step 5: Commit** `feat: curved brightness/volume scales`

---

### Task 7: Лаунчер — поиск и запуск приложений

**Files:**
- Create: `logic/fuzzy.js`, `logic/exec.js`, `tests/fuzzy.test.js`, `tests/exec.test.js`, `launcher/Launcher.qml`
- Modify: `shell.qml` (IpcHandler), `~/.config/niri/apps.kdl:13`

**Interfaces:**
- Consumes: `Theme`.
- Produces: `logic/fuzzy.js`: `score(query: string, text: string): real|null` (null = не совпало; подпоследовательность без учёта регистра, бонус за начало слова/слова подряд), `filter(query, items: var, keyFn): var` (отсортировано по score desc, пустой query → items как есть).
- Produces: `logic/exec.js`: `parseExec(execString: string): string[]` — убрать field codes `%f %F %u %U %d %D %n %N %i %c %k %v %m`, разбить по пробелам с учётом двойных кавычек.
- Produces: IPC: `IpcHandler { target: "launcher"; function toggle(): void }` в shell.qml; вызов `qs -c nightdrive ipc call launcher toggle`.

- [ ] **Step 1: Failing tests**

fuzzy: `score("fir","Firefox")` > 0; `score("xyz","Firefox")` === null; `score("ff","Firefox")` > `score("frfx","Firefox")`… (порядок: непрерывное совпадение выше); регистр игнорируется; filter сортирует. exec: `parseExec('foo --bar %u')` → `["foo","--bar"]`; `parseExec('"my app" --x %F')` → `["my app","--x"]`.

- [ ] **Step 2: Run → FAIL. Step 3: реализовать fuzzy.js/exec.js (guarded module.exports). Step 4: Run → PASS.**

- [ ] **Step 5: Launcher.qml**

PanelWindow: anchors все 4 (затемнение экрана полупрозрачным ink), слой Overlay, keyboardFocus OnDemand, `visible: false`. Центр: Rectangle 600 px, radius 12, ink, border neon 1 px: TextInput (фокус при открытии) + ListView 8 строк: иконка (`DesktopEntry.icon` через Quickshell.Image icon provider или `image://icon/<name>` — сверить с docs), name, genericName тускло. Модель: `filter(query, DesktopEntries.applications.values.filter(e => !e.noDisplay), e => e.name)`. Enter: выбранная entry → если `runInTerminal`: `Quickshell.execDetached(["kitty","-e",...parseExec(entry.execString)])` иначе `entry.execute()`; закрыть. Esc: закрыть. Пустой список + Enter → ничего (Review Focus 4). Клик мимо окна → закрыть.

- [ ] **Step 6: IpcHandler + rebind**

shell.qml: IpcHandler toggle. `~/.config/niri/apps.kdl:13`: `Mod+D ... { spawn-sh "qs -c nightdrive ipc call launcher toggle"; }` (hotkey-overlay-title="Launcher: nightdrive").

- [ ] **Step 7: Smoke**

Mod+D → лаунчер; «fir» → Firefox первый; Enter запускает; Esc закрывает; повторный Mod+D закрывает; терминальное приложение открывается в kitty.

- [ ] **Step 8: Commit** `feat: launcher app search + launch`

---

### Task 8: `/`-режим — команды power/window/screenshot/config

**Files:**
- Create: `logic/commands.js`, `tests/commands.test.js`, `launcher/CommandMenu.qml`
- Modify: `launcher/Launcher.qml`

**Interfaces:**
- Consumes: `fuzzy.filter`, `Theme`.
- Produces: `logic/commands.js`:
  - `COMMANDS: var` — дерево: `{ id, label, children?: var, action?: { kind: "niri"|"sh"|"spawn", args: string[] } }`.
  - `parseQuery(text: string): { mode: "apps"|"commands", path: string[], query: string }` — не начинается с `/` → apps; `/` → commands, path пуст; `/power ` → path ["power"]; `/power re` → path ["power"], query "re".
  - `resolve(path: string[]): var|null` — узел дерева или null.
- Produces: `CommandMenu.qml`: ListView по `resolve(path).children` отфильтрованным `filter(query, ..., c => c.label)`; Enter на листе → выполнить action, закрыть; Enter на узле → углубиться; Backspace на пустом query → на уровень вверх, из корня `/` → apps-режим.

Дерево команд (точные action):
- power: lock `{spawn,["swaylock"]}`, logout `{niri,["action","quit","--skip-confirmation"]}` (флаг проверен), suspend `{sh,["systemctl","suspend"]}`, reboot `{sh,["systemctl","reboot"]}`, poweroff `{sh,["systemctl","poweroff"]}`.
- window: close `{niri,["action","close-window"]}`, fullscreen `{niri,["action","fullscreen-window"]}`, maximize `{niri,["action","maximize-window-to-edges"]}`, float `{niri,["action","toggle-window-floating"]}`, center `{niri,["action","center-column"]}`, width 33/50/67/95% `{niri,["action","set-column-width","33%"]}`…, move to ws 1..9 `{niri,["action","move-column-to-workspace","N"]}`.
- screenshot: area `{niri,["action","screenshot"]}`, screen `{niri,["action","screenshot-screen"]}`, window `{niri,["action","screenshot-window"]}`.
- niri config: по файлу на `~/.config/niri/*.kdl` `{spawn,["zeditor","<path>"]}` (список статический: config, apps, input, layout, colors, animations, rules, binds).
- wifi, bluetooth: узлы-заглушки `{id:"wifi",label:"Wi-Fi",children:[]}` — заполнит Task 9.

- [ ] **Step 1: Failing tests**

parseQuery: `""` → apps; `"fire"` → apps query fire; `"/"` → commands path [] query ""; `"/power"` → path ["power"] query ""; `"/power re"` → path ["power"] query "re"; `"/nope x"` → path ["nope"]. resolve: `["power"]` → узел с 5 детьми; `["nope"]` → null; `[]` → корень. Все листья COMMANDS имеют action с kind и непустым args (обход дерева в тесте).

- [ ] **Step 2: Run → FAIL. Step 3: реализовать commands.js. Step 4: Run → PASS.**

- [ ] **Step 5: CommandMenu + интеграция**

Launcher: `parseQuery(input.text)` управляет режимом; apps-список и CommandMenu переключаются без пересоздания окна. Выполнение action: niri → `Quickshell.execDetached(["niri","msg",...args])`, sh/spawn → execDetached(args). Подменю рисует хлебные крошки `/ power ›`.

- [ ] **Step 6: Smoke**

`/` → список категорий; `/power` → 5 пунктов; `/window close` Enter → фокусное окно закрылось; `/screenshot screen` → скриншот в ~/Pictures/Screenshots; Esc на любом уровне закрывает; Backspace из `/power` → `/`, ещё → apps.

- [ ] **Step 7: Commit** `feat: command mode — power, window, screenshot, config`

---

### Task 9: `/wifi` и `/bluetooth`

**Files:**
- Modify: `services/Net.qml` (networks/connect), `logic/commands.js` (динамические узлы), `launcher/CommandMenu.qml` (async-списки, поле пароля)
- Create: `services/Bt.qml`

**Interfaces:**
- Consumes: `Net`, `CommandMenu`.
- Produces: singleton `Bt`: `powered: bool`, `devices: var` (`{mac, name, connected}`), `function refresh()`, `function setPower(on)`, `function connect(mac)`, `function disconnect(mac)` — Process `bluetoothctl` (show / devices / info / power / connect / disconnect), парсинг stdout.
- Produces: `Net.networks(cb)` — `iwctl station wlan0 get-networks` (ANSI-коды-strip), `Net.connect(ssid, pass, cb)` — `iwctl --passphrase <pass> station wlan0 connect <ssid>`; cb(ok: bool, err: string).

- [ ] **Step 1: Net/Bt async**

Реализовать функции; таймаут Process 10 s → cb(false, "timeout"); ошибка парсинга/пустой вывод → cb(false, stderr/пусто) (Review Focus 5). Strip ANSI: регулярка `/\x1b\[[0-9;]*m/g` — чистая функция `logic/ansi.js` + тест (strip на строке с кодами → чистый текст).

- [ ] **Step 2: Динамические узлы команд**

commands.js: `wifi`/`bluetooth` получают `dynamic: "net"|"bt"` вместо children; CommandMenu при входе в динамический узел вызывает refresh и строит список: toggle power (grass/steel по состоянию), сети/устройства (connected → grass-метка), для wifi-сети без открытого доступа — поле пароля (TextInput заменяет строку поиска, Esc отмена).

- [ ] **Step 3: Smoke**

`/wifi` → список сетей, текущая с меткой; выкл/вкл wifi работает (проверить `iwctl station wlan0 show`); `/bluetooth` → спаренные устройства, connect/disconnect; выключенный адаптер → понятная строка-ошибка, не зависание.

- [ ] **Step 4: Commit** `feat: wifi/bluetooth command menus`

---

### Task 10: Финальная проверка и полировка

**Files:**
- Modify: всё по результатам чек-листа; `README.md` (запуск, зависимости, хоткеи)

- [ ] **Step 1: Полный чек-лист из спеки**

Прогнать все пункты «Проверка» спеки + Review Focus 1–5 вручную, записать результаты в README-секцию «Проверено».

- [ ] **Step 2: Производительность**

`top -b -n 5 -p $(pgrep -f 'qs -c nightdrive') | tail -1` в покое (островок свёрнут) → CPU ~0%. Если нет — найти таймер/Binding-цикл, исправить.

- [ ] **Step 3: Анимации**

Все переходы 200 ms OutCubic, без рывков при ховер-входе/выходе и notification-шторме.

- [ ] **Step 4: Commit** `chore: polish, verification checklist, README`

### Task 11: Foundation — Material иконки и дисплейный шрифт

**Spec:** docs/superpowers/specs/2026-12-01-nightdrive-redesign-delta.md (вступление + assets).

**Files:**
- Create: `ui/MaterialIcon.qml` (или `theme/MaterialIcon.qml` — на усмотрение исполнителя, зарегистрировать в `bar/qmldir` или новом `ui/qmldir`)
- Create: `logic/icons.js` — карта имя→codepoint, парсит `assets/MaterialSymbolsRounded.codepoints` при сборке (сгенерировать компактный литерал-файл НЕ нужно — js-файл с литералом объекта, руками выбранные иконки; полный список не тянуть в память)
- Modify: `theme/Theme.qml` — `displayFont: string` ("Interdimensional")

**Interfaces:**
- Produces: `MaterialIcon { name: string; pixelSize: int; fill: bool; color: color }` — Text с `font.family: "Material Symbols Rounded"`, `font.variableAxes: { "FILL": fill ? 1 : 0, "wght": 400 }` (Qt 6.12; проверять на qs — если variableAxes не работает в 0.3.2, fallback: FILL=0 для всех + TODO).
- Produces: `Theme.displayFont` — строка "Interdimensional".
- icons.js: `exports.cp("wifi") → 0xe63e`; names минимум: wifi bluetooth bolt battery_full battery_charging_full memory hard_drive monitor search lock logout restart_alt power_settings_new screenshot_monitor close notifications pause play_arrow skip_next skip_previous volume_up brightness_6 check refresh arrow_back arrow_forward cancel chevron_right graphic_eq dns lan.

- [ ] **Step 1: Тест** — node --test: icons.js возвращает правильные codepoints для всех имён из списка, кидает на неизвестное имя.
- [ ] **Step 2: Реализация** — MaterialIcon + Theme.displayFont + icons.js; fc-list подтверждает оба шрифта (уже установлены).
- [ ] **Step 3: Smoke** — временный /tmp конфиг с MaterialIcon{wifi} и Text displayFont "Interdimensional 88" → скриншот, глифы не «tofu».
- [ ] **Step 4: Commit** `feat(ui): material icon helper + display font`

### Task 12: Frame v2 — углы-шкалы, внутренние углы островка, collapsed-контент

**Spec:** delta D1, D2, D3.

**Files:**
- Modify: `bar/Frame.qml` (убрать SideScale с краёв; добавить угловые дуги + fillets вокруг островка + edge-scroll зоны)
- Modify: `bar/Island.qml` (collapsed: RAM слева / время центр / батарея+иконка справа, высота ≤34, displayFont для цифр)
- Modify/Create: `logic/sysinfo.js` (уже есть cpu/mem; storage percent добавить), `services/` (поллинг `df -P /` Process 5s — куда поместить решает исполнитель, предложений: SysInfo.qml)

**Interfaces:**
- Produces: Frame property `islandWidth: real` — прокидывается из shell.qml (Island.width → Frame.islandWidth); Frame рисует fillets r≈10 вокруг центрального выреза шириной islandWidth + 8.
- Produces: corner arcs — яркость top-left (plasma), звук top-right (neon); radius ≈ 22, stroke ≈ 3.5, round caps, base ring steel@0.25, fill opacity ≥ 0.75, glow-пульс на изменение значения (~600ms затухание), hover → tooltip-проценты. Click-through.
- Produces: edge scroll — зоны шириной 8px по левому/правому краю frame-окна: wheel → brightnessctl set 5%+/5%- (лево), wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+/5%- (право). MouseArea wheel, mask Region только на этих зонах (остальное click-through).
- Produces: Island collapsed слоты: слева `memory` icon + RAM% (цвет steel→neon при >90%), справа battery: charging → `bolt` (grass) + %, иначе `battery_full` + %; всё в displayFont 14–15px; высота островка ≤ 34px.

- [ ] **Step 1: Тесты** — node --test: storagePercent логика (парсинг df вывода), edge-scroll команды (эмулируемая дельта wheel → корректная команда).
- [ ] **Step 2: Реализация** — fillets path (Shape/Canvas на выбор), corner arcs (PathArc quarter-circle), edge zones, collapsed-слоты.
- [ ] **Step 3: Smoke** — живой перезапуск qs: скриншоты углов (arc fill при 30%/60% видны на скрине), fillets не дырявят рамку, wheel на краю меняет яркость/громкость, время по центру (сравнить x центра окна).
- [ ] **Step 4: Commit** `feat(bar): corner gauges, island fillets, collapsed v2, edge scroll`

### Task 13: Expanded island v2 — toggles, system widget, mini-player

**Spec:** delta D4.

**Files:**
- Modify: `bar/IslandPanel.qml` + новые секции (`bar/TogglesSection.qml`, `bar/SystemSection.qml`, `bar/MiniPlayerSection.qml` — имена на усмотрение)
- Modify: `bar/Island.qml` (expanded-высота ~ 340–420, springy)

**Interfaces:**
- Toggles row: wifi/bluetooth — icon+label+state (Net.powered/Bt.powered через существующие services), click → toggle; loading state при выполнении команды.
- System widget: 3 мини-бара CPU/RAM/Storage (SysInfo + df); клик по виджету → gnome-system-monitor (DesktopEntries.byId("gnome-system-monitor").execute()).
- Mini-player: существующий Mpris-сервис T4; cover (image) или `graphic_eq` плейсхолдер, title·artist, play/pause/prev/next.
- Notifs-список T5 остаётся секцией ниже.
- Все секции друг под другом в одной карте шириной ~380px; раскрытие/сворачивание — spring.

- [ ] **Step 1: Тесты** — node --test: парсинг df (если трогается), новые helper-функции (напр. clamp статуса загрузки).
- [ ] **Step 2: Реализация.**
- [ ] **Step 3: Smoke** — живой qs: hover → раскрытие, toggles реально переключают wifi/bt (проверить iwctl/bluetoothctl состояние после клика), клик открывает gnome-system-monitor, мини-плеер с AyuGram/mpris-плеером.
- [ ] **Step 4: Commit** `feat(island): expanded v2 — toggles, system widget, mini-player`

### Task 14: Launcher и `/`-команды v2 — flat, MRU, полировка

**Spec:** delta D5.

**Files:**
- Modify: `launcher/Launcher.qml`, `logic/commands.js`, `logic/fuzzy.js`, новый `logic/mru.js`, `shell.qml` (FileView state)

**Interfaces:**
- commands.js: resolve() возвращает ПЛОСКИЙ массив leaf-команд: { icon, label, hint, run } — навигация по подменю удалена; динамические wifi/bt — команды вида «Connect Wi-Fi…», выбор переключает в сетевой список (второй view mode остаётся).
- mru.js: load()/record(id)/sortList(items) — FileView `~/.local/state/nightdrive/launcher-mru.json` (XDG_STATE_HOME, создать каталог); формат { id: { n: count, t: lastTs } }; sort — по n desc, tie → t desc, rest → текущий порядок.
- Launcher row: 40px, MaterialIcon 22px FILL, app-иконки image://icon/, label + hint справа (kind для команд, genericName для приложений); hover glow, selection — неоновое подчёркивание 2px; open/close — spring scale 0.96→1 + fade.

- [ ] **Step 1: Тесты** — node --test: mru.js record/sort/persist-format; flat resolve (все leaf присутствуют, иконки проставлены, нет групп-узлов).
- [ ] **Step 2: Реализация.**
- [ ] **Step 3: Smoke** — qs: / → плоский список с иконками, фильтр, выбор «Connect Wi-Fi…» → список сетей; запуск приложений двигает вверх MRU после рестарта qs.
- [ ] **Step 4: Commit** `feat(launcher): flat commands, mru persistence, polish`

### Task 15: Fluidity pass — пружины и микро-взаимодействия

**Spec:** delta D6.

**Files:**
- Modify: все файлы с `Behavior on` + NumberAnimation (bar/, launcher/, ui/)

**Interfaces:**
- Числовые Behavior → SpringAnimation (spring 3–4, damping 0.9–1.0, mass 1.1, epsilon 0.01–0.1 по величине); исключения: opacity-фейды можно оставить Ease (или spring — на усмотрение).
- Hover: scale 1.02 на секциях островка/строках лаунчера/toggles; press 0.98.
- Island expand/collapse: width+height morph единым spring; notification pill slide — spring.

- [ ] **Step 1: Инвентаризация** — grep всех Behavior/Animation, список в отчёт.
- [ ] **Step 2: Реализация** — замены + hover/press.
- [ ] **Step 3: Smoke** — живой qs: открытие/закрытие островка и лаунчера без рывков и без «бесконечного дрожания» (spring пересеттливается), шторм уведомлений не трясёт пилюлю.
- [ ] **Step 4: Commit** `refactor(ui): spring animations + micro-interactions`
