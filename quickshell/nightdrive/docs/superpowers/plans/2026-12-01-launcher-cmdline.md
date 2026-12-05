# Лаунчер-командная строка (Mod+D, «Б на подложке А») Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Mod+D = клавиатурная командная строка системы: глаголы с аргументами (`vol 40`, `wp sunset`) + fuzzy-подложка по реестру (действия + приложения), без плиток и секций.

**Architecture:** единый реестр `logic/registry.js` (парс ввода → verb-режим / fuzzy-режим / args-варианты), Launcher.qml остаётся окном (fade/focus), внутри — поле + плоский список строк; динамические виды CommandMenu разбираются на аргумент-источники реестра.

**Tech Stack:** Quickshell/QML, node --test для logic, DesktopEntries (Quickshell) для приложений.

**Spec:** `docs/superpowers/specs/2026-12-01-launcher-cmdline-design.md`

## Global Constraints

- v1 = только глаголы + приложения; старые ~30 действий commands.js НЕ переносятся (решение юзера).
- Никаких плиток/hero/секций «Часто|Буфер|Команды»; клипборд-цепочка удаляется.
- Приложения через встроенный `DesktopEntries.applications` — свой парсер .desktop НЕ писать.
- Мини-превью обоев: иконка 24px слева строки, Image cache:false, sourceSize ограничен.
- Мгновенные действия (vol/bright/lock/exit/shot/notifclear): закрыть лаунчер + OSD (Hud.nudge); асинхронные (wp/wifi/bt): держать открытым со статус-строкой.
- Внешние входы (клики легенды wifi/bt/wp) сохраняются: open(prefill="wifi ") и т.п.
- История = существующий `~/.local/state/nightdrive/launcher-mru.json` (mru.js), новый файл не создаётся.
- Тема: Theme.* палитра (живая), Oxanium для чисел/лейблов; hover — только визуал.

## Review Focus

1. Пустой ввод должен показывать реестр в MRU-порядке (действия+приложения вперемешку), а не пустой список — тест в Task 2.
2. Неизвестный глагол («vool 40») не должен молча упасть: fuzzy-фолбэк находит «vol»/«Громкость» — тест в Task 2.
3. `wp sunset` при несуществующем файле: статус-ошибка скрипта в строке статуса, лаунчер не закрывается — тест мока Wall в Task 3.
4. Клик легенды wifi при открытом лаунчере: префилл заменяет запрос целиком, фокус в поле сохраняется — ручная проверка в Task 5.
5. Русский keyword («громкость») находит глагол vol в fuzzy-режиме — тест в Task 2.

---

### Task 1: logic/registry.js — реестр и парс ввода

**Files:**
- Create: `logic/registry.js`
- Test: `tests/registry.test.js`

**Interfaces:**
- Produces: `parseQuery(query: string) -> {mode:"verb", verb:string, argsText:string} | {mode:"fuzzy", terms:string}`; `REGISTRY: Array<{verb, name, icon, hint, args:boolean, keywords:string[], run}>`; `verbsIndex()` — точные verb-строки.
- Пункты run-контракта QML-стороны (Task 3): `run(argsText, ctx)`; ctx подставляется QML (см. Task 3), в logic — чистые данные.

- [ ] **Step 1: failing test** — `tests/registry.test.js`: `parseQuery("vol 40")` → `{mode:"verb",verb:"vol",argsText:"40"}`; `parseQuery("vol")` → verb, argsText:""; `parseQuery("громкость 30")` → verb "vol" (keyword); `parseQuery("vool 4")` → `{mode:"fuzzy",...}` (неизвестный глагол); `parseQuery("sunset")` → fuzzy; `parseQuery("")` → fuzzy с terms:""; REGISTRY содержит ровно глаголы v1: vol, bright, wp, wifi, bt, shot, lock, exit, notifclear (args: vol/bright/wp/wifi/bt/shot=true, остальные false).
- [ ] **Step 2:** `node --test tests/registry.test.js` → FAIL (module missing).
- [ ] **Step 3:** реализовать `logic/registry.js` (паттерн logic/wall.js: "use strict", module.exports, чистые функции; REGISTRY — данные с run-заглушками `null`, привязка в QML).
- [ ] **Step 4:** тест PASS.
- [ ] **Step 5:** commit `feat(launcher): registry + query parser (verb mode / fuzzy fallback)`.

### Task 2: logic/launcher.js — строки результата (rewrite)

**Files:**
- Modify (rewrite): `logic/launcher.js`
- Test: `tests/launcher.test.js` (rewrite)

**Interfaces:**
- Consumes: `parseQuery`, `REGISTRY` (Task 1); `logic/fuzzy.js` (существующий), `logic/mru.js` (существующий).
- Produces: `buildRows(query, deps) -> Array<Row>` где `Row = {id:string, icon:string, title:string, hint:string, thumb:string(path|"") , kind:"action"|"app"|"arg", run(ctx)}`; `deps = {apps:[{id,name,icon,entry}], walls:[{name,path,current}], wifi:[{name,...}], bt:[{name,...}], mru:{}, wallThumb:true, netScan(), btScan()}`. `argsOptions(item, deps)` → строки-варианты аргументов (wp → стены+random; wifi → сети; bt → устройства; vol/bright → пресеты «25/50/75/+5/-5/mute»; shot → «area/screen/win»).

- [ ] **Step 1: failing test** — пустой запрос → все действия+приложения, порядок по mru (n,t); «wp » → строки стен + первая «Random wallpaper» (thumb у стен = path); «vol 40» → одна строка-действие с hint «установить громкость»; «wifi » без сетей → строка-заглушка «сканирую…» с netScan(); неизвестное «firefox» → fuzzy-приложение первым; русский «громкость» → строка глагола vol.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** реализовать buildRows/argsOptions в logic/launcher.js (старые buildSections/чипы/буфер удаляются).
- [ ] **Step 4:** PASS; удалить устаревшие тесты commands.test.js-части про секции (перенести живые в новый файл).
- [ ] **Step 5:** commit `feat(launcher): flat result rows (mru empty state, args options, apps fuzzy)`.

### Task 3: services-хук и выполнение (RegistryHost.qml)

**Files:**
- Create: `services/RegistryHost.qml` (singleton: deps-сборка + выполнение run + MRU-запись + статус/OSD-решения)
- Modify: `services/qmldir` (+ singleton RegistryHost 1.0)
- Test: чисто QML — ручной смоук в Task 5; логика уже покрыта Task 2.

**Interfaces:**
- Consumes: `buildRows` (Task 2); сервисы `Wall`, `Net`, `BT`, `Notifs`, `Audio`, `Backlight`, `Hud`, `logic/exec.js`, `logic/mru.js`.
- Produces: `property var rows`; `function refresh(query)` (пересобрать rows, дёрнуть netScan/btScan при соотв. args-режиме); `function activate(row)` (вызвать run с ctx: `{closeWithOsd(name), keepStatus(msg), record(id)}`); `signal statusChanged(string)`.

- [ ] **Step 1:** создать RegistryHost.qml (паттерн Wall.qml: Item-синглтон; мгновенные глаголы → ctx.closeWithOsd → Hud.nudge + launcher close сигнал; асинхронные → keepStatus; app-run → execute() + record).
- [ ] **Step 2:** qmldir-строка; `qs` перезапуск позже (Task 5 смоук).
- [ ] **Step 3:** commit `feat(launcher): RegistryHost singleton (deps, activate, osd/status policy)`.

### Task 4: Launcher.qml — поле + плоский список (rewrite UI)

**Files:**
- Modify (rewrite): `launcher/Launcher.qml` (613 → ~300)
- Modify: `launcher/ResultsView.qml` (упростить до плоского списка строк: иконка 24 / thumb 24 / title / hint справа / неон-выделение; удалить hero/чипы/буфер)
- Modify: `launcher/CommandMenu.qml` — удалить файл (динамические виды стали args-строками реестра)
- Modify: `shell.qml` — openCommandView(view) → launcher.open(prefill); убрать pendingCommandView/epoch

**Interfaces:**
- Consumes: RegistryHost.rows / refresh / activate / statusChanged (Task 3).
- Produces: `function open(prefill: string)`; клавиатура: Enter/↑↓/Tab/Esc; Tab = автодополнение verb/имени из первой строки.

- [ ] **Step 1:** переписать Launcher.qml: поле (placeholder «> команда…»), биндинг onTextChanged → RegistryHost.refresh(query), ListView строк (ResultsView-делегат), клавиатура (существующие хендлеры переиспользовать), статус-строка под полем (statusChanged), префилл-вход.
- [ ] **Step 2:** удалить CommandMenu.qml + его упоминания; shell.qml-упрощение.
- [ ] **Step 3:** `node --test` → все тесты green; `pkill -x qs; setsid qs -c nightdrive` → лог без ошибок (кроме известного Island.qml:293).
- [ ] **Step 4:** ручной смоук юзером (Mod+D: пустой/«vol 40»/«wp »/«firefox»/Tab/Esc/клики легенды).
- [ ] **Step 5:** commit `feat(launcher)!: Mod+D = командная строка (глаголы + fuzzy); секции/плитки/буфер удалены`.

### Task 5: чистка legacy + финальный гейт

**Files:**
- Delete: `logic/commands.js`, `logic/clipboard.js`, `services/Clipboard.qml`, `tests/commands.test.js`, старые части `logic/launcher.js` (если остались)
- Modify: всё, что их импортирует (grep по repo)

**Interfaces:** — (удаление); grep-гейт обязателен.

- [ ] **Step 1:** `grep -rn "commands.js\|clipboard.js\|Clipboard.qml\|CommandMenu" launcher/ services/ shell.qml logic/` → удалить мёртвые импорты.
- [ ] **Step 2:** полный `node --test` → green; qs-лог чистый; `niri validate` не задет (не трогали).
- [ ] **Step 3:** commit `chore(launcher): remove v3 sections/clipboard legacy`.

## Self-Review

- Spec coverage: глаголы (T1), args-варианты+пустой ввод (T2), OSD/статус-политика (T3), клавиатура/префилл/список (T4), удаления (T5) — покрыто.
- Типы: Row-поля и buildRows-сигнатура согласованы T2↔T3↔T4.
- Review Focus: п.1/2/5 → T1-T2 тесты; п.3 → T2 тест мока Wall + T3 keepStatus; п.4 → T4 ручной смоук.
