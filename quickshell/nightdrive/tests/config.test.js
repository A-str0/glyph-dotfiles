"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

// Настраиваемый реестр (спека 2026-12-04-commands-config-notifs): чистое ядро
// слияния встроенных команд с commands.toml и подстановки {{...}}.
// QML-сторона (services/Commands.qml) только грузит TOML → mergeRegistry;
// RegistryHost/launcher.js живут на результате.
const { mergeRegistry, substitute } = require("../logic/config.js");

const BUILTIN = [
  { verb: "vol", name: "Громкость", icon: "volume_up", hint: "установить громкость", args: true, keywords: ["громкость", "звук"], run: null },
  { verb: "lock", name: "Заблокировать", icon: "lock", hint: "заблокировать экран", args: false, keywords: [], run: null },
];

// --- mergeRegistry: встроенные без cfg ---

test("mergeRegistry: без cfg — копия встроенных, пустые aliases/errors", () => {
  const r = mergeRegistry(BUILTIN, null);
  assert.deepEqual(r.commands.map(c => c.verb), ["vol", "lock"]);
  assert.deepEqual(r.aliases, {});
  assert.deepEqual(r.errors, []);
  assert.notEqual(r.commands[0], BUILTIN[0], "встроенные не мутируются");
});

test("mergeRegistry: кривой cfg (строка/массив) — встроенные + error, не исключение", () => {
  for (const cfg of ["x", [], 42]) {
    const r = mergeRegistry(BUILTIN, cfg);
    assert.equal(r.commands.length, 2);
    assert.equal(r.errors.length, 1);
  }
});

// --- переопределение полей ---

test("mergeRegistry: icon/hint/keywords/args переопределяются", () => {
  const r = mergeRegistry(BUILTIN, {
    commands: { vol: { icon: "speaker", hint: "ню", keywords: ["гр"], args: ["10", "20"] } },
  });
  const vol = r.commands.find(c => c.verb === "vol");
  assert.equal(vol.icon, "speaker");
  assert.equal(vol.hint, "ню");
  assert.deepEqual(vol.keywords, ["гр"]);
  assert.deepEqual(vol.args, ["10", "20"]);
  assert.equal(vol.name, "Громкость", "не тронутое поле остаётся");
  assert.deepEqual(r.errors, []);
});

test("mergeRegistry: exec перекрывает встроенную, keep_open/status/params задаются", () => {
  const r = mergeRegistry(BUILTIN, {
    commands: { lock: { exec: "swaylock -f", keep_open: true, status: "блокирую", params: true } },
  });
  const lock = r.commands.find(c => c.verb === "lock");
  assert.equal(lock.exec, "swaylock -f");
  assert.equal(lock.keepOpen, true);
  assert.equal(lock.status, "блокирую");
  assert.equal(lock.params, true);
  assert.equal(lock.args, false, "args остаётся встроенным");
});

test("mergeRegistry: disable выкидывает встроенную", () => {
  const r = mergeRegistry(BUILTIN, { commands: { lock: { disable: true } } });
  assert.deepEqual(r.commands.map(c => c.verb), ["vol"]);
});

// --- свои команды ---

test("mergeRegistry: новая команда без exec → error, не добавляется", () => {
  const r = mergeRegistry(BUILTIN, { commands: { music: { icon: "music" } } });
  assert.deepEqual(r.commands.map(c => c.verb), ["vol", "lock"]);
  assert.equal(r.errors.length, 1);
  assert.match(r.errors[0], /music/);
});

test("mergeRegistry: новая команда с exec — дефолты (terminal/args true/params true)", () => {
  const r = mergeRegistry(BUILTIN, {
    commands: { music: { exec: "playerctl play-pause" } },
  });
  const music = r.commands.find(c => c.verb === "music");
  assert.equal(music.exec, "playerctl play-pause");
  assert.equal(music.icon, "terminal");
  assert.equal(music.name, "music");
  assert.equal(music.hint, "playerctl play-pause");
  assert.equal(music.args, true);
  assert.equal(music.params, true);
  assert.equal(music.keepOpen, false);
  assert.deepEqual(r.errors, []);
});

test("mergeRegistry: пустой/нестроковый exec в поле → error, поле не применено", () => {
  const r = mergeRegistry(BUILTIN, { commands: { vol: { exec: "" } } });
  assert.equal(r.commands.find(c => c.verb === "vol").exec, null);
  assert.equal(r.errors.length, 1);
});

// --- алиасы ---

test("mergeRegistry: алиас на существующий глагол → aliases[alias]=verb", () => {
  const r = mergeRegistry(BUILTIN, { aliases: { v: "vol" } });
  assert.deepEqual(r.aliases, { v: "vol" });
  assert.equal(r.commands.filter(c => c.verb === "v").length, 0, "глагольный алиас не плодит команду");
  assert.deepEqual(r.errors, []);
});

test("mergeRegistry: алиас на свободную строку → synthetic-команда exec", () => {
  const r = mergeRegistry(BUILTIN, { aliases: { ff: "firefox" } });
  const ff = r.commands.find(c => c.verb === "ff");
  assert.ok(ff, "synthetic-команда добавлена");
  assert.equal(ff.exec, "firefox");
  assert.equal(ff.params, true);
  assert.equal(ff.args, true);
  assert.equal(ff.icon, "terminal");
  assert.deepEqual(r.aliases, {});
});

test("mergeRegistry: алиас конфликтует с глаголом → error, игнор", () => {
  const r = mergeRegistry(BUILTIN, { aliases: { vol: "lock" } });
  assert.deepEqual(r.aliases, {});
  assert.equal(r.errors.length, 1);
  assert.match(r.errors[0], /vol/);
});

test("mergeRegistry: алиас с нестроковым значением → error", () => {
  const r = mergeRegistry(BUILTIN, { aliases: { x: 42 } });
  assert.deepEqual(r.aliases, {});
  assert.equal(r.errors.length, 1);
});

test("mergeRegistry: алиас на own-команду из того же файла", () => {
  const r = mergeRegistry(BUILTIN, {
    commands: { music: { exec: "playerctl play" } },
    aliases: { m: "music", mm: "playerctl next" },
  });
  assert.deepEqual(r.aliases, { m: "music" });
  assert.equal(r.commands.find(c => c.verb === "mm").exec, "playerctl next");
});

// --- substitute ---

test("substitute: {{arg}}/{{args}}/{{query}}", () => {
  assert.equal(substitute("a {{arg}} b", { arg: "X", args: "X Y", query: "vol X Y" }), "a X b");
  assert.equal(substitute("{{args}}", { args: "X Y" }), "X Y");
  assert.equal(substitute("{{query}}", { query: "vol 40" }), "vol 40");
});

test("substitute: {{1}}..{{9}} — слова args (фолбэк arg)", () => {
  assert.equal(substitute("{{1}}-{{2}}", { args: "one two three" }), "one-two");
  assert.equal(substitute("{{2}}", { arg: "solo" }), "");
  assert.equal(substitute("{{9}}", { args: "a b" }), "");
});

test("substitute: пустой контекст, не-строка, неизвестный плейсхолдер", () => {
  assert.equal(substitute("x{{arg}}y", {}), "xy");
  assert.equal(substitute("x{{arg}}y", null), "xy");
  assert.equal(substitute(null, { arg: "X" }), "");
  assert.equal(substitute("{{nope}} {{arg}}", { arg: "Y" }), "{{nope}} Y");
});

test("substitute: значение с пробелами подставляется как есть (сырой текст)", () => {
  assert.equal(substitute('echo "{{arg}}"', { arg: 'a b' }), 'echo "a b"');
});

test("substitute: пробелы внутри скобок допустимы", () => {
  assert.equal(substitute("{{ arg }}", { arg: "Z" }), "Z");
});
