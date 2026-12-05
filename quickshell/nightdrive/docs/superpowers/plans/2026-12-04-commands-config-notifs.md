# Настраиваемые команды + уведа в баре + пароль Wi-Fi — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Лаунчер читает команды/алиасы из `commands.toml` (свои, переопределение встроенных, параметры); уведомление заполняет свёрнутый бар и разворачивается под курсором; защищённый Wi-Fi спрашивает пароль прямо в лаунчере.

**Architecture:** Чистые функции конфигурации — в `logic/config.js` (node-тесты). QML-синглтон `services/Commands.qml` грузит TOML через `python3 -c tomllib→json` и держит merged-реестр; `RegistryHost` подменяет `deps.REGISTRY`/`parseQuery`, исполняет `exec` через `sh -c`. Уведа — отдельный компонент `bar/NotifBar.qml` + перенос строк в `logic/notif.js`. Пароль — режим ввода в `launcher/Launcher.qml`, подключение в `RegistryHost`.

**Tech Stack:** Quickshell (Qt Quick), JS-модули без require, `node --test`, Python stdlib `tomllib`.

**Spec:** `docs/superpowers/specs/2026-12-04-commands-config-notifs-design.md`

## Global Constraints

- JS-модули в `logic/` — standalone: никаких `require` между ними (QML-import ломается); зависимости через параметры/deps.
- Все новые JS-функции — без `this`, покрыты `node --test`.
- Существующие тесты не удалять; `node --test` зелёный на каждом коммите.
- QML-синглтоны с I/O — корень `Item` (QtObject не держит детей); импорты `Quickshell`, `Quickshell.Io`.
- Ошибки парсинга конфига не роняют шелл: статус-строка + предыдущая конфигурация.
- Вывод процессов читать из stdout/stderr, **никогда** не полагаться на `exitCode` в `onRunningChanged` (race quickshell).
- Внешний вид — палитра `Theme.*`, иконки только из `logic/icons.js` (новые — вписать codepoint туда же).
- Коммиты — по одному на задачу, сообщение `feat(...)`/`fix(...)`.

## Review Focus

1. Кривой/пустой `commands.toml` — лаунчер продолжает работать на встроенных.
2. Алиас на команду vs алиас на запуск — резолв не путает режимы и не дублируется в списке.
3. `{{...}}`-подстановка: значения с пробелами/кавычками не ломают `sh -c` неожиданно (документировано как «сырой текст»).
4. Уведа в баре: ховер не открывает панель легенды и не убивает уведомление; таймер корректно пауз/резюм.
5. Пароль Wi-Fi: неверный пароль → остаёмся в режиме; успех → закрытие + статус; пароль не утекает в MRU/лог.

---

### Task 1: `logic/config.js` — merge и подстановка (чистое ядро)

**Files:**
- Create: `logic/config.js`
- Create: `tests/config.test.js`

**Interfaces:**
- `mergeRegistry(builtin, cfg)` → `{commands: Command[], aliases: {[alias]: verb}, errors: string[]}`
  - `Command = {verb, name, icon, hint, args: true|false|string[], keywords: string[], params: boolean, exec: string|null, keepOpen: boolean, status: string}`
  - `cfg = {commands?: {[verb]: {icon?, hint?, keywords?, args?, params?, exec?, disable?, keep_open?, status?}}, aliases?: {[alias]: string}}`
  - Встроенный + файл: поля файла заменяют соответствующие; `exec` перекрывает нативную реализацию (оставляем `exec`, натив остаётся в RegistryHost,优先级 у exec); `disable: true` выкидывает.
  - Новый глагол без `exec` → error, не добавляется.
  - Алиас: значение совпадает с `verb` в commands (после merge) → `aliases[alias] = verb`; иначе создаётся synthetic-команда `{verb: alias, exec: <значение>, params: true, args: true, icon: "terminal", hint: <значение>, name: alias}` (алиас на запуск).
  - Алиас, совпадающий с существующим verb — error, игнор.
- `substitute(template, ctx)` → string; `ctx = {arg?, args?, query?}`; `{{arg}}`, `{{args}}`, `{{query}}`, `{{1}}`…`{{9}}` (слова из `args ?? query ?? ""`), неизвестные `{{x}}` остаются как есть; не-строка template → `""`.

- [x] **Step 1:** `tests/config.test.js` — RED: override icon/hint/keywords/args; новый глагол с exec; новый без exec → error; disable; alias→verb; alias→exec (synthetic, params true); alias на занятый verb → error; битый cfg (null, commands-массив вместо объекта) → встроенные + error, не исключение; substitute: все плейсхолдеры, пустой ctx, значение с пробелами, неизвестный плейсхолдер.
- [x] **Step 2:** `node --test tests/config.test.js` → падает (модуля нет).
- [x] **Step 3:** реализовать `logic/config.js` (чистые функции, `module.exports` в конце — как в остальных logic-файлах; в QML импортируется целиком).
- [x] **Step 4:** `node --test tests/config.test.js` зелёный.
- [x] **Step 5:** commit `feat(config): merge реестра команд и подстановка {{...}} (commands.toml, чистое ядро)`.

### Task 2: `logic/registry.js`/`logic/launcher.js` — алиасы, params, exec-строки

**Files:**
- Modify: `logic/registry.js`
- Modify: `logic/launcher.js`
- Modify: `tests/registry.test.js`
- Modify: `tests/launcher.test.js`

**Interfaces:**
- `parseQuery(query, aliases?)` — второй необязательный аргумент `{[alias]: verb}`: точное совпадение первого токена с алиасом заменяет токен на verb ДО resolveVerb (аргумент `v 40` → `{mode:"verb", verb:"vol", argsText:"40"}`); остальное без изменений; старые вызовы `parseQuery(q)` работают.
- `buildRows(query, deps)`: `deps.commands` (Command[] вместо/вместе с `REGISTRY`; `normalizeDeps` берёт `commands ?? REGISTRY`), `deps.parseQuery(query)` уже с алиасами (замыкание RegistryHost).
  - Команда с `params:true` и непустым argsText → одна action-строка `verb:argsText` (выполняется exec-подстановкой), без arg-вариантов.
  - Команда с `params:true` и пустым argsText → arg-варианты из `args` (если `args` — массив), иначе одна action-строка `verb` (готова к вводу хвоста); `args: true` без списка — как сейчас (живые данные для wp/wifi/bt; для прочих — одна action-строка).
  - Команда с `exec` и `params:false` — одна action-строка при пустом хвосте; с непустым хвостом — fuzzy (не выполняется), как `args:false`.
  - `title` глагольных строк — `verb`; `hint` — `command.hint` (для synthetic — сама команда).
- `argsOptions(item, deps)`: если `item.args` — массив строк/`{label,value}` → варианты из него (для всех, включая свои); `true` → прежние ветки (wp/wifi/bt/пресеты shot).

- [x] **Step 1:** RED-тесты: alias-резолв в parseQuery (алиас глагола с args, алиас без args, неизвестный алиас не ломает); `buildRows` custom exec (`args`-список → arg-строки; `params` + хвост → одна action); встроенный с переопределёнными `args` (например `vol` → `["10","20"]`); synthetic alias-команда в списке/поиске.
- [x] **Step 2:** прогнать — падает.
- [x] **Step 3:** реализовать в registry.js (aliases-параметр) и launcher.js (normalizeDeps.commands, ветки params/args-массив, argsOptions).
- [x] **Step 4:** `node --test` весь набор зелёный.
- [x] **Step 5:** commit `feat(launcher): алиасы, params и произвольные args-списки в строках реестра`.

### Task 3: `services/Commands.qml` + проводка в RegistryHost

**Files:**
- Create: `services/Commands.qml`
- Modify: `services/qmldir`
- Modify: `services/RegistryHost.qml`
- Modify: `shell.qml` (только если нужен Binding — по факту не нужен)

**Interfaces:**
- `Commands` (singleton Item): `property var commands` (default `RegistryLogic.REGISTRY`), `property var aliases: ({})`, `property var errors: []`, `property string lastError: ""`; внутри — `FileView {path: HOME+"/.config/quickshell/nightdrive/commands.toml", watchChanges:true}` + `Process {command:["python3","-c","import tomllib,json,sys;print(json.dumps(tomllib.load(open(sys.argv[1],'rb'))))", <path>]}`; onStreamFinished: окно — stdout JSON (пустой stdout → встроенные, `lastError=""`); не-JSON/ошибка → `lastError` из stderr, конфигурация не меняется. Отсутствие файла → встроенные без ошибки.
- `RegistryHost`: `deps()` → `commands: Commands.commands`, `parseQuery: q => RegistryLogic.parseQuery(q, Commands.aliases)`; `refresh()` при `Commands.errors`/`lastError` — `statusChanged("commands.toml: "+… )`.
- `RegistryHost.activate`: перед switch — найти команду по verb; если у неё есть `exec` → `runExec(command, argsText, ctx)` (перекрывает натив); `runExec` = `RegistryConfig.substitute(cmd.exec, {arg: argsText, args: argsText, query: lastQuery})` → `Quickshell.execDetached(["sh","-c",cmd])`; `keepOpen ? keepStatus(...) : closeWithOsd?` — по умолчанию `ctx.closeWithOsd` нельзя (kind неизвестен) → просто `closeRequested()` через новый ctx.close(); добавить `ctx.close()` в makeCtx (`root.closeRequested()`).
- Неизвестный verb → `statusChanged("нет команды: "+verb)` вместо молчания.

- [x] **Step 1:** написать `services/Commands.qml` + qmldir (`singleton Commands 1.0`).
- [x] **Step 2:** проводка RegistryHost (deps/activate/runExec/ctx.close) и статус ошибок.
- [x] **Step 3:** создать пример `commands.toml` в репо (`docs/commands.example.toml`) с комментариями — копируется юзером в `~/.config/quickshell/nightdrive/commands.toml`.
- [x] **Step 4:** `pkill -x qs; setsid qs -c nightdrive &` → лог без ошибок (кроме известного Island.qml:291). Живой смоук: скопировать пример в конфиг, `ipc call launcher open "music "`, убедиться строками args; убрать файл → встроенные вернулись.
- [x] **Step 5:** commit `feat(launcher): commands.toml — свои команды, переопределение встроенных, hot-reload`.

### Task 4: уведа в свёрнутом баре (`bar/NotifBar.qml`, `logic/notif.js`)

**Files:**
- Create: `bar/NotifBar.qml` (перенос — нативный Text.wrap + maximumLineCount;
  отдельный `logic/notif.js` не нужен: contentHeight — единственный источник
  высоты, JS-перенос дал бы второй)
- Modify: `bar/Island.qml` (состояния и таймер)
- Modify: `bar/qmldir` (если компонент регистрируется)

**Interfaces:**
- `wrapLines(text, cols, maxLines)` → `{lines: string[], truncated: boolean}`: мягкий перенос по словам (слово длиннее строки — жёсткий разрез), схлопывание переводов строк в пробел, `cols<=0` → `[]`.
- `NotifBar : Item`: properties `notif` (object: `{appName, summary, body, critical}`), `expanded` (bool, ховер), `maxCompactLines: 3`, `maxExpandedLines: 10`; `implicitWidth` = 460 (compact) / 560 (expanded), `implicitHeight` = по числу строк (lineHeight 18, паддинги); текст: строка 1 `appName · summary` (paper, bold summary), далее body; критичное — `border.color = Theme.blood`; хвост «…» если truncated; MouseArea: клик → `Notifs.invokeDefault(id)`, иконка `close` справа сверху → `Notifs.dismiss(id)`; hover-in/out → сигналы `hoverChanged(bool)`.
- `Island`: в состоянии `notification` ширина/высота = `notifBar` (анимация Behavior 150ms); часы/RAM/батарея скрыты (collapsedBar заменяется NotifBar); `HoverHandler`: если `state==="notification"` → `notifBar.expanded=true`, НЕ `root.expanded=true`; `collapseTimer` не запускать; на unhover → `notifBar.expanded=false` + `leaveTimer` 800 мс → возобновить `notifTimer` с остатком (property `notifRemaining`).
- Несколько живых: показывать последнюю; счётчик `● N` (Notifs.liveCount>1) слева от close.

- [x] **Step 1:** RED-тесты `wrapLines`: короткий текст → 1 строка; длинный → перенос по словам; слово длиннее cols → разрез; `maxLines` → truncated true и «…» добавляет UI (в функции — флаг); пустой текст/`cols<=0`.
- [x] **Step 2:** `node --test tests/notif.test.js` падает.
- [x] **Step 3:** реализовать `logic/notif.js`.
- [x] **Step 4:** `bar/NotifBar.qml` + Island-состояния/таймер; `pkill -x qs` перезапуск, лог чистый.
- [x] **Step 5:** живой смоук: `notify-send -t 0 "Тест" "Первая строка тела... длинный текст"` → бар занят, высота по строкам, ховер разворачивает до 10 строк и держит; уход — доживает таймер; клик — закрывает.
- [x] **Step 6:** commit `feat(bar): уведа заполняет свёрнутый бар, ховер разворачивает карточку`.

### Task 5: пароль Wi-Fi в лаунчере

**Files:**
- Modify: `services/RegistryHost.qml`
- Modify: `launcher/Launcher.qml`
- Modify: `logic/launcher.js` (если строка-вариант сети получает hint security)
- Modify: `tests/launcher.test.js` (hint/secutiry-независимо)

**Interfaces:**
- `RegistryHost`: signal `passwordRequested(string ssid)`; `connectWifi(ssid)` — сначала `Net.connect(ssid, "", cb)`; cb(ok=false) → если сеть в `wifiList` имеет `security !== "open"` → `passwordRequested(ssid)`; иначе статус. `connectWifiWithPassword(ssid, pass)` — тот же путь, ошибка → `wifiPasswordError(ssid, msg)` (новый сигнал) без выхода из режима.
- `Launcher.qml`: `property string passwordFor: ""`, `property bool passwordMode: false`; при `passwordRequested` → `passwordMode=true`, `passwordFor=ssid`, `passwordInput.text=""`, focus; TextInput `echoMode: TextInput.Password`, placeholder `пароль для «SSID»`; Enter → `RegistryHost.connectWifiWithPassword`; Esc → выход из режима, `RegistryHost.refresh(text)`; ошибка → остаёмся, статус-строка показывает текст; успех (`closeRequested` от RegistryHost) → закрытие лаунчера.
- Пароль не попадает в `record()`/`lastQuery` (не вызываем refresh с ним; поле отдельное).

- [x] **Step 1:** RED: в `tests/launcher.test.js` — сеть с `security:"psk"` присутствует в arg-строках с hint или без (как решим: hint = ssid, без пароля); тест `parseQuery` не ломается. Основное — QML, потому тест ограничен контрактом строк.
- [x] **Step 2:** реализовать `connectWifi`/`connectWifiWithPassword` + сигналы в RegistryHost (busy-guard на `connBusy`, таймаут 30 c).
- [x] **Step 3:** режим пароля в Launcher.qml (отдельный TextInput, поверх списка, скрывает результаты).
- [x] **Step 4:** живой смоук: `ipc call launcher open "wifi "` → выбрать закрытую сеть → появляется поле пароля; неверный пароль → статус ошибки и режим не закрылся; верный → подключение; Esc → назад.
- [x] **Step 5:** `node --test` зелёный; commit `feat(launcher): ввод пароля Wi-Fi при подключении к защищённой сети`.

### Task 6: README + финальная проверка

**Files:**
- Modify: `README.md`
- Modify: `.superpowers/sdd/.../progress.md` (нет — новый конвейер, запись в доках спеки/плана достаточно)

- [x] **Step 1:** README: раздел «Команды» — путь `commands.toml`, пример из спеки, плейсхолдеры, алиасы; «Уведомления» — ховер-карточка; «Wi-Fi» — пароль.
- [x] **Step 2:** полный `node --test` (ожидание: 215 + новые).
- [x] **Step 3:** `pkill -x qs; setsid qs -c nightdrive &`; лог: только известные предупреждения; проверить `ls`/stderr пуст.
- [x] **Step 4:** commit `docs: настраиваемые команды, уведа-карточка, пароль Wi-Fi`.

## Итог (2026-12-04)

Все 6 задач выполнены. Отклонение: Task 4 без `logic/notif.js`/тестов —
перенос строк нативный (`Text.wrap` + `maximumLineCount`), `contentHeight` —
единственный источник высоты карточки. Коммиты: 8d488a7 (T1), 248e417 (T2),
545206c (T3), bf203e9 (T4), f2d2408 (T5), 80e9a76 (T6-README).
Тесты: 242/242. Скрин-смоуки: пресеты `music`/`v`, пароль Wi-Fi (пустое и с
ошибкой), уведа в пилюле. Ховер-раскрытие карточки и реальный ввод пароля
нажатиями не проверялись (нет средств эмуляции ввода) — логика проверена
чтением, поле отрисовано.
