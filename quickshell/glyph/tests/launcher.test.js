"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

// План 2026-12-01-launcher-cmdline, Task 2: плоские строки результата
// (buildRows + argsOptions) для командного лаунчера. Тесты на РЕАЛЬНЫХ
// соседях (registry.parseQuery/REGISTRY, fuzzy.score, mru.sortList) через
// deps-injection — launcher.js standalone (QML-import без require).
// Проверяем наблюдаемое поведение: состав строк, id/kind (по ним Task 3
// binds run и запускает скан), mru-порядок пустого состояния, двунаправ-
// ленный fuzzy-скоринг — а не внутреннее устройство.
const { buildRows, argsOptions, resolveWallName, selectedRow, completionForRow, hasNoResults } = require("../logic/launcher.js");
const Registry = require("../logic/registry.js");
const Fuzzy = require("../logic/fuzzy.js");
const Mru = require("../logic/mru.js");

const APPS = [
  { id: "firefox", name: "Firefox", icon: "web-browser", entry: {} },
  { id: "files", name: "Files", icon: "file-manager", entry: {} },
  { id: "foot", name: "Foot", icon: "terminal", entry: {} },
];
const WALLS = [
  { name: "sunset", path: "/tmp/walls/sunset.png", current: true },
  { name: "forest", path: "/tmp/walls/forest.png", current: false },
];

const baseDeps = overrides => Object.assign({
  apps: APPS,
  walls: WALLS,
  wifi: [],
  bt: [],
  mru: {},
  wallThumb: true,
  netScan: () => {},
  btScan: () => {},
  REGISTRY: Registry.REGISTRY,
  parseQuery: Registry.parseQuery,
  score: Fuzzy.score,
  sortList: Mru.sortList,
}, overrides || {});

// --- Пустой запрос: только приложения (команды живут за «/»), порядок mru. ---

test("buildRows: пустой запрос — только приложения, unseen в исходном порядке", () => {
  const rows = buildRows("", baseDeps());
  assert.deepEqual(rows.map(r => r.id), ["firefox", "files", "foot"]);
  assert.ok(rows.every(r => r.kind === "app"));
});

test("buildRows: пустой запрос — mru-порядок (n desc, t desc, unseen последними)", () => {
  const rows = buildRows("", baseDeps({
    mru: { firefox: { n: 5, t: 200 }, vol: { n: 2, t: 100 }, files: { n: 1, t: 300 } },
  }));
  // vol — команда, в пустом состоянии её нет
  assert.deepEqual(rows.map(r => r.id), ["firefox", "files", "foot"]);
});

test("buildRows: пустой запрос — равный n сортируется по t (свежее выше)", () => {
  const rows = buildRows("", baseDeps({
    mru: { files: { n: 1, t: 100 }, firefox: { n: 1, t: 200 } },
  }));
  assert.equal(rows[0].id, "firefox");
  assert.equal(rows[1].id, "files");
});

test("buildRows: '/ ' — все 9 команд в исходном порядке, kind action", () => {
  const rows = buildRows("/", baseDeps());
  assert.deepEqual(rows.map(r => r.id), [
    "vol", "bright", "wp", "wifi", "bt", "shot", "lock", "exit", "notifclear",
  ]);
  for (const r of rows) {
    assert.equal(r.run, null); // привязку делает Task 3 (RegistryHost)
    assert.equal(r.thumb, "");
    assert.equal(r.kind, "action");
    assert.equal(typeof r.title, "string");
    assert.equal(typeof r.hint, "string");
    assert.equal(typeof r.icon, "string");
  }
  const vol = rows.find(r => r.id === "vol");
  assert.equal(vol.title, "vol");
  assert.equal(vol.hint, "установить громкость");
  assert.equal(vol.icon, "volume_up");
});

test("buildRows: '/' + фильтр — команды по скорингу ('/о' → несколько команд, без приложений)", () => {
  const rows = buildRows("/о", baseDeps());
  const ids = rows.map(r => r.id);
  assert.ok(ids.includes("wp") && ids.includes("notifclear"), "фильтр по keyword-ам");
  assert.ok(ids.every(id => Registry.REGISTRY.some(c => c.verb === id)), "только команды");
  for (const r of rows) assert.equal(r.kind, "action");
});

test("buildRows: '/гром' резолвится в глагол vol — сразу его варианты, не фильтр", () => {
  assert.equal(Registry.parseQuery("/гром").mode, "verb");
  assert.deepEqual(buildRows("/гром", baseDeps()).map(r => r.id),
    ["vol:25", "vol:50", "vol:75", "vol:+5", "vol:-5", "vol:mute"]);
});

test("buildRows: не-строка вместо запроса — как пустой (fuzzy terms '')", () => {
  const rows = buildRows(undefined, baseDeps());
  assert.equal(rows.length, 3);
});

// --- Verb-режим, args:true, пустые args → ТОЛЬКО args-варианты. ---

test("buildRows: 'wp ' — первая строка «Random wallpaper», дальше стены с thumb=path", () => {
  const rows = buildRows("/wp ", baseDeps());
  assert.deepEqual(rows.map(r => r.id), [
    "wp:random", "wp:/tmp/walls/sunset.png", "wp:/tmp/walls/forest.png",
  ]);
  assert.deepEqual(rows.map(r => r.title), ["Random wallpaper", "sunset", "forest"]);
  assert.deepEqual(rows.map(r => r.thumb), ["", "/tmp/walls/sunset.png", "/tmp/walls/forest.png"]);
  for (const r of rows) {
    assert.equal(r.kind, "arg");
    assert.equal(r.run, null);
  }
});

test("buildRows: wallThumb:false — у стен thumb пуст (превью выключает QML-слой)", () => {
  const rows = buildRows("/wp ", baseDeps({ wallThumb: false }));
  assert.deepEqual(rows.map(r => r.thumb), ["", "", ""]);
});

test("buildRows: 'громкость' (русский keyword → verb vol) — пресетные arg-строки vol", () => {
  const rows = buildRows("/громкость", baseDeps());
  assert.deepEqual(rows.map(r => r.id), ["vol:25", "vol:50", "vol:75", "vol:+5", "vol:-5", "vol:mute"]);
  for (const r of rows) assert.equal(r.kind, "arg");
  assert.ok(rows.every(r => r.hint === "установить громкость"));
});

test("buildRows: 'bright' — пресеты без mute; 'shot' — area/screen/win", () => {
  assert.deepEqual(
    buildRows("/bright", baseDeps()).map(r => r.id),
    ["bright:25", "bright:50", "bright:75", "bright:+5", "bright:-5"],
  );
  assert.deepEqual(
    buildRows("/shot", baseDeps()).map(r => r.id),
    ["shot:area", "shot:screen", "shot:win"],
  );
});

test("buildRows: 'wifi ' без сетей — одна строка-заглушка «сканирую…» (id метит скан, run null)", () => {
  const rows = buildRows("/wifi ", baseDeps());
  assert.equal(rows.length, 1);
  assert.equal(rows[0].id, "wifi:__scan__");
  assert.equal(rows[0].title, "сканирую…");
  assert.equal(rows[0].kind, "arg");
  assert.equal(rows[0].run, null); // скан запускает Task 3 по этому id, не logic
});

test("buildRows: 'wifi ' с сетями — строка на сеть, скана нет; 'bt ' аналогично", () => {
  const rows = buildRows("/wifi ", baseDeps({ wifi: [{ name: "HomeNet" }, { name: "CafeNet" }] }));
  assert.deepEqual(rows.map(r => r.id), ["wifi:HomeNet", "wifi:CafeNet"]);
  assert.deepEqual(rows.map(r => r.title), ["HomeNet", "CafeNet"]);

  const btRows = buildRows("/bt ", baseDeps({ bt: [{ name: "Phone" }] }));
  assert.deepEqual(btRows.map(r => r.id), ["bt:Phone", "bt:off"]);

  const btEmpty = buildRows("/bt ", baseDeps());
  assert.deepEqual(btEmpty.map(r => r.id), ["bt:__scan__", "bt:off"]);
  assert.equal(btEmpty[0].title, "сканирую…");
});

// --- Verb-режим с argsText → одна строка-действие. ---

test("buildRows: 'vol 40' — ровно одна строка-действие с hint «установить громкость»", () => {
  const rows = buildRows("/vol 40", baseDeps());
  assert.equal(rows.length, 1);
  assert.deepEqual(rows[0], {
    id: "vol:40",
    icon: "volume_up",
    title: "vol",
    hint: "установить громкость",
    thumb: "",
    kind: "action",
    run: null,
  });
});

test("buildRows: args:false глаголы — одна execute-строка при любом argsText (args игнорируются)", () => {
  assert.deepEqual(buildRows("/lock", baseDeps()).map(r => r.id), ["lock"]);
  assert.deepEqual(buildRows("/lock please", baseDeps()).map(r => r.id), ["lock"]);
  assert.equal(buildRows("/lock", baseDeps())[0].kind, "action");
  assert.deepEqual(buildRows("/exit", baseDeps()).map(r => r.id), ["exit"]);
  assert.deepEqual(buildRows("/notifclear", baseDeps()).map(r => r.id), ["notifclear"]);
});

// --- Fuzzy-режим: неизвестный запрос → действия + приложения по скорингу. ---

test("buildRows: 'firefox' — fuzzy-приложение первым (и единственным), kind app", () => {
  const rows = buildRows("firefox", baseDeps());
  assert.equal(rows.length, 1);
  assert.equal(rows[0].id, "firefox");
  assert.equal(rows[0].kind, "app");
  assert.equal(rows[0].title, "Firefox");
});

test("buildRows: 'fo' — несколько приложений по убыванию score (отрицательный балл — не матч-отказ)", () => {
  // «fo» не резолвится в глагол (resolveVerb не находит кандидата) → fuzzy.
  // Foot: f в начале слова + o подряд = 17; Firefox: разреженное fo = -8 —
  // матч всё равно есть (score null, а не отрицательный = нет матча).
  assert.equal(Fuzzy.score("fo", "Foot"), 17);
  assert.equal(Fuzzy.score("fo", "Firefox"), -8);
  const rows = buildRows("fo", baseDeps());
  assert.deepEqual(rows.map(r => r.id), ["foot", "firefox"]);
});

test("buildRows: '/vool 4' (неизвестный глагол) — фильтр команд находит vol, не падает молча", () => {
  // Контракт двунаправленного скоринга (ruling Task 2): forward по полям
  // name/hint/keywords (score("vool","vol")=null — verb вперёд бесполезен),
  // reverse score(поле, terms) — включая verb-строку.
  assert.equal(Fuzzy.score("vol", "vool 4"), 13);
  const rows = buildRows("/vool 4", baseDeps());
  assert.equal(rows.length, 1);
  assert.equal(rows[0].id, "vol");
  assert.equal(rows[0].kind, "action");
  assert.equal(rows[0].title, "vol");
});

test("buildRows: '/включи громкость' — русский keyword находит vol (reverse-скоринг)", () => {
  assert.equal(Fuzzy.score("громкость", "включи громкость"), 59);
  const rows = buildRows("/включи громкость", baseDeps());
  assert.equal(rows[0].id, "vol");
  assert.equal(rows[0].kind, "action");
});

test("buildRows: без «/» глаголы не попадают в результаты ('vol' → пусто среди приложений)", () => {
  assert.deepEqual(buildRows("vol", baseDeps()), []);
});

test("buildRows: запрос без матчей — пустой список", () => {
  assert.deepEqual(buildRows("zzzz", baseDeps()), []);
});

// --- argsOptions: прямые unit-контракты строк-вариантов. ---

test("argsOptions: vol — шесть пресетов с hint глагола; shot — area/screen/win", () => {
  const vol = Registry.REGISTRY.find(i => i.verb === "vol");
  const rows = argsOptions(vol, baseDeps());
  assert.deepEqual(rows.map(r => r.id), ["vol:25", "vol:50", "vol:75", "vol:+5", "vol:-5", "vol:mute"]);
  assert.ok(rows.every(r => r.kind === "arg" && r.hint === "установить громкость"));

  const shot = Registry.REGISTRY.find(i => i.verb === "shot");
  assert.deepEqual(
    argsOptions(shot, baseDeps()).map(r => r.id),
    ["shot:area", "shot:screen", "shot:win"],
  );
});

test("argsOptions: wp — random первым, thumb стен = path; неизвестный глагол — пусто", () => {
  const wp = Registry.REGISTRY.find(i => i.verb === "wp");
  const rows = argsOptions(wp, baseDeps());
  assert.equal(rows[0].id, "wp:random");
  assert.equal(rows[0].title, "Random wallpaper");
  assert.equal(rows[1].thumb, "/tmp/walls/sunset.png");
  assert.deepEqual(argsOptions({ verb: "unknown", args: true }, baseDeps()), []);
});

// --- Финальное ревью (2026-12-02) п.3/п.5: резолв имени стены, bt off,
// --- пустая папка стен. ---

test("resolveWallName: точное имя без регистра сильнее подстроки", () => {
  const walls = [
    { name: "Sunset", path: "/tmp/walls/sunset.png", current: false },
    { name: "sunset beach", path: "/tmp/walls/sunset beach.png", current: false },
  ];
  assert.equal(resolveWallName("sunset", walls), walls[0]);
  assert.equal(resolveWallName("SUNSET", walls), walls[0]);
  assert.equal(resolveWallName("Beach", walls), walls[1]);
});

test("resolveWallName: подстрока двунаправленная («sunset.png» находит «sunset»), регистр свободный", () => {
  const walls = [{ name: "sunset", path: "/tmp/walls/sunset.png", current: false }];
  assert.equal(resolveWallName("sunset.png", walls), walls[0]);
  assert.equal(resolveWallName("UNSET", walls), walls[0]);
});

test("resolveWallName: нет матча / кривой вход — null", () => {
  const walls = [{ name: "forest", path: "/tmp/walls/forest.png", current: false }];
  assert.equal(resolveWallName("sunset", walls), null);
  assert.equal(resolveWallName("", walls), null);
  assert.equal(resolveWallName("forest", undefined), null);
  assert.equal(resolveWallName("forest", [null, {}, { path: "/x" }]), null);
});

test("buildRows: 'bt ' — устройства, последняя строка «Выключить Bluetooth» (id bt:off, ревью п.3)", () => {
  const rows = buildRows("/bt ", baseDeps({ bt: [{ name: "Phone" }] }));
  assert.deepEqual(rows.map(r => r.id), ["bt:Phone", "bt:off"]);
  assert.equal(rows[1].title, "Выключить Bluetooth");
  assert.equal(rows[1].kind, "arg");
  assert.equal(rows[1].run, null); // выключение адаптера привязывает RegistryHost
});

test("buildRows: 'bt ' без устройств — заглушка скана + bt:off", () => {
  assert.deepEqual(buildRows("/bt ", baseDeps()).map(r => r.id), ["bt:__scan__", "bt:off"]);
});

test("buildRows: 'wp ' с пустой папкой — random + информер wp:__empty__ (ревью п.5: не ошибка CLI)", () => {
  const rows = buildRows("/wp ", baseDeps({ walls: [] }));
  assert.deepEqual(rows.map(r => r.id), ["wp:random", "wp:__empty__"]);
  assert.equal(rows[1].title, "Папка пуста — ~/Pictures/Wallpapers");
  assert.equal(rows[1].kind, "arg");
  assert.equal(rows[1].run, null); // информер — не действие
});

test("buildRows: MRU-контракт двойной записи (ревью п.2) — пара «vol:40»+«vol» поднимает голый глагол над неиспользованными", () => {
  // Список команд «/» сортирует по голым id: одного «vol:40» недостаточно.
  // RegistryHost.activate обязан записать и verb-корень — тест фиксирует
  // сортировку, которую даёт пара ключей (пишет её QML-слой).
  let mru = Mru.record({}, "firefox", 100);
  mru = Mru.record(mru, "firefox", 150); // n:2 — firefox свежеиспользованный лидер
  mru = Mru.record(mru, "vol:40", 200);
  mru = Mru.record(mru, "vol", 200);
  const rows = buildRows("/", baseDeps({ mru }));
  assert.deepEqual(rows.map(r => r.id), [
    "vol",
    "bright", "wp", "wifi", "bt", "shot", "lock", "exit", "notifclear",
  ]);
  // пустой ввод — приложения, MRU-порядок
  assert.deepEqual(buildRows("", baseDeps({ mru })).map(r => r.id), ["firefox", "files", "foot"]);
});

// --- Настраиваемые команды (2026-12-04): params, свои args-списки, deps.commands. ---

const MUSIC = { verb: "music", name: "Музыка", icon: "terminal", hint: "playerctl", args: true, keywords: [], params: true, exec: "playerctl" };

// Зеркало проводки RegistryHost: parseQuery замыкается на тот же список команд.
const depsWithCommands = (commands, overrides) => baseDeps(Object.assign({
  commands,
  parseQuery: q => Registry.parseQuery(q, { commands }),
}, overrides || {}));

test("buildRows: params + пустой хвост — одна голая строка-действие", () => {
  const rows = buildRows("/music", depsWithCommands(Registry.REGISTRY.concat([MUSIC])));
  assert.deepEqual(rows.map(r => [r.id, r.kind]), [["music", "action"]]);
});

test("buildRows: params + хвост — одна строка-действие с аргументом в id", () => {
  const rows = buildRows("/music next", depsWithCommands(Registry.REGISTRY.concat([MUSIC])));
  assert.deepEqual(rows.map(r => r.id), ["music:next"]);
});

test("buildRows: params + args-список — при пустом хвосте варианты, при хвосте действие", () => {
  const cmd = Object.assign({}, MUSIC, { args: ["play", { label: "Пауза", value: "pause" }] });
  const deps = depsWithCommands(Registry.REGISTRY.concat([cmd]));
  assert.deepEqual(buildRows("/music", deps).map(r => [r.id, r.title, r.kind]), [
    ["music:play", "play", "arg"],
    ["music:pause", "Пауза", "arg"],
  ]);
  assert.deepEqual(buildRows("/music next", deps).map(r => r.id), ["music:next"]);
});

test("buildRows: переопределённый args у встроенной vol перекрывает пресеты", () => {
  const vol = Object.assign({}, Registry.REGISTRY.find(c => c.verb === "vol"), { args: ["10", "20"] });
  const rows = buildRows("/vol", depsWithCommands([vol]));
  assert.deepEqual(rows.map(r => r.id), ["vol:10", "vol:20"]);
});

test("buildRows: deps.commands заменяет встроенный набор (список команд и фильтр)", () => {
  const commands = Registry.REGISTRY.concat([MUSIC]);
  // пустой ввод — приложения; список команд — только за «/»
  const empty = buildRows("", depsWithCommands(commands, { apps: [] }));
  assert.deepEqual(empty, []);
  const all = buildRows("/", depsWithCommands(commands, { apps: [] }));
  assert.ok(all.some(r => r.id === "music"), "своя команда в списке команд");
  const fuzzy = buildRows("/музыка", depsWithCommands(commands, { apps: [] }));
  assert.deepEqual(fuzzy.map(r => r.id), ["music"]);
});

test("selectedRow: returns the row attached to the current (not first) delegate", () => {
  const second = { kind: "app", id: "files", title: "Files" };
  assert.equal(selectedRow({ row: second }), second);
});

test("selectedRow: missing or malformed current delegates return null", () => {
  assert.equal(selectedRow(null), null);
  assert.equal(selectedRow(undefined), null);
  assert.equal(selectedRow({}), null);
  assert.equal(selectedRow({ row: "files" }), null);
});

test("completionForRow: preserves app, command, and argument completion formats", () => {
  assert.equal(completionForRow({ kind: "app", title: "Files" }, false), "Files");
  assert.equal(completionForRow({ kind: "action", id: "lock" }, false), "/lock");
  assert.equal(completionForRow({ kind: "action", id: "vol" }, true), "/vol ");
  assert.equal(completionForRow({ kind: "action", id: "vol:40" }, false), "/vol 40");
  assert.equal(completionForRow({ kind: "arg", id: "vol:50" }, false), "/vol 50");
});

test("completionForRow: ignores status placeholders and malformed rows", () => {
  assert.equal(completionForRow({ kind: "arg", id: "wifi:__scan__" }, false), null);
  assert.equal(completionForRow({ kind: "arg", id: "wp:__empty__" }, false), null);
  assert.equal(completionForRow(null, false), null);
  assert.equal(completionForRow({ kind: "other", id: "lock" }, false), null);
});

test("hasNoResults: only non-blank queries with zero rows have no results", () => {
  assert.equal(hasNoResults("", 0), false);
  assert.equal(hasNoResults("  ", 0), false);
  assert.equal(hasNoResults("zzzz", 0), true);
  assert.equal(hasNoResults("zzzz", 1), false);
  assert.equal(hasNoResults(null, 0), false);
});
