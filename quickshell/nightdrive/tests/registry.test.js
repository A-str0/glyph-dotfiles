"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { parseQuery, REGISTRY, verbsIndex } = require("../logic/registry.js");
const { cp } = require("../logic/icons.js");

// --- parseQuery: команды только за «/» (2026-12-04), без него — приложения. ---

test("parseQuery: '/vol 40' → verb vol, argsText '40'", () => {
  assert.deepEqual(parseQuery("/vol 40"), { mode: "verb", verb: "vol", argsText: "40" });
});

test("parseQuery: '/vol' → verb vol без аргументов", () => {
  assert.deepEqual(parseQuery("/vol"), { mode: "verb", verb: "vol", argsText: "" });
});

test("parseQuery: '/громкость 30' → verb vol по keyword", () => {
  assert.deepEqual(parseQuery("/громкость 30"), { mode: "verb", verb: "vol", argsText: "30" });
});

test("parseQuery: '/VOL 40' → регистр первого токена не важен", () => {
  assert.deepEqual(parseQuery("/VOL 40"), { mode: "verb", verb: "vol", argsText: "40" });
});

test("parseQuery: края и лишние пробелы срезаются ('  /vol   40  ')", () => {
  assert.deepEqual(parseQuery("  /vol   40  "), { mode: "verb", verb: "vol", argsText: "40" });
});

test("parseQuery: без «/» глагол не срабатывает — 'vol 40' это поиск приложений", () => {
  assert.deepEqual(parseQuery("vol 40"), { mode: "fuzzy", terms: "vol 40" });
  assert.deepEqual(parseQuery("громкость"), { mode: "fuzzy", terms: "громкость" });
});

// --- parseQuery: verb-режим по нечёткому совпадению с ЕДИНСТВЕННЫМ глаголом. ---

test("parseQuery: '/wif 5' → verb wifi (нечёткий кандидат единственный)", () => {
  assert.deepEqual(parseQuery("/wif 5"), { mode: "verb", verb: "wifi", argsText: "5" });
});

test("parseQuery: '/b' → verbs с terms (нечёткие bright и bt — двусмысленно)", () => {
  assert.deepEqual(parseQuery("/b"), { mode: "verbs", terms: "b" });
});

// --- parseQuery: список команд («/») и fuzzy-фолбэк. ---

test("parseQuery: '/' → verbs с пустым terms (весь список команд)", () => {
  assert.deepEqual(parseQuery("/"), { mode: "verbs", terms: "" });
  assert.deepEqual(parseQuery("///"), { mode: "verbs", terms: "" });
  assert.deepEqual(parseQuery("  /  "), { mode: "verbs", terms: "" });
});

test("parseQuery: '/vool 4' → verbs с фильтром (неизвестный глагол — список команд)", () => {
  assert.deepEqual(parseQuery("/vool 4"), { mode: "verbs", terms: "vool 4" });
});

test("parseQuery: 'vool 4' без «/» → fuzzy (команды не участвуют)", () => {
  assert.deepEqual(parseQuery("vool 4"), { mode: "fuzzy", terms: "vool 4" });
});

test("parseQuery: 'sunset' → fuzzy", () => {
  assert.deepEqual(parseQuery("sunset"), { mode: "fuzzy", terms: "sunset" });
});

test("parseQuery: '' → fuzzy с пустым terms (пустой ввод — MRU Task 2)", () => {
  assert.deepEqual(parseQuery(""), { mode: "fuzzy", terms: "" });
});

test("parseQuery: не-строка → fuzzy '' (защита от undefined-биндинга)", () => {
  assert.deepEqual(parseQuery(undefined), { mode: "fuzzy", terms: "" });
  assert.deepEqual(parseQuery(null), { mode: "fuzzy", terms: "" });
});

// --- REGISTRY: ровно глаголы v1, контракт полей. ---

test("REGISTRY: ровно глаголы v1 в фиксированном порядке", () => {
  assert.deepEqual(REGISTRY.map(item => item.verb), [
    "vol", "bright", "wp", "wifi", "bt", "shot", "lock", "exit", "notifclear",
  ]);
});

test("REGISTRY: args=true у vol/bright/wp/wifi/bt/shot, false у остальных", () => {
  const byVerb = {};
  for (const item of REGISTRY) byVerb[item.verb] = item.args;
  assert.deepEqual(byVerb, {
    vol: true,
    bright: true,
    wp: true,
    wifi: true,
    bt: true,
    shot: true,
    lock: false,
    exit: false,
    notifclear: false,
  });
});

test("REGISTRY: run: null во всех пунктах — привязку делает QML-слой (Task 3)", () => {
  for (const item of REGISTRY) assert.equal(item.run, null);
});

test("REGISTRY: name/icon/hint — непустые строки, keywords — непустые строки", () => {
  for (const item of REGISTRY) {
    assert.equal(typeof item.name, "string");
    assert.ok(item.name.length > 0, `name пуст у ${item.verb}`);
    assert.equal(typeof item.icon, "string");
    assert.ok(item.icon.length > 0, `icon пуст у ${item.verb}`);
    assert.equal(typeof item.hint, "string");
    assert.ok(item.hint.length > 0, `hint пуст у ${item.verb}`);
    assert.ok(Array.isArray(item.keywords) && item.keywords.length > 0, `keywords пусты у ${item.verb}`);
    for (const k of item.keywords) {
      assert.equal(typeof k, "string");
      assert.ok(k.length > 0, `пустой keyword у ${item.verb}`);
    }
  }
});

test("REGISTRY: иконки известны icons.js (cp не кидает — QML-рендер не упадёт)", () => {
  for (const item of REGISTRY) assert.equal(typeof cp(item.icon), "number");
});

// --- verbsIndex: точные verb-строки. ---

test("verbsIndex: те же строки, что verb'ы REGISTRY", () => {
  assert.deepEqual(verbsIndex(), REGISTRY.map(item => item.verb));
});

test("parseQuery: ведущий слэш отсекается — «/wp» и «/wp suns» это verb wp (мышечная память CommandMenu)", () => {
  assert.deepEqual(parseQuery("/wp"), { mode: "verb", verb: "wp", argsText: "" });
  assert.deepEqual(parseQuery("/wp suns"), { mode: "verb", verb: "wp", argsText: "suns" });
  assert.deepEqual(parseQuery("//vol 40"), { mode: "verb", verb: "vol", argsText: "40" });
  // без слэша — приложение, а не глагол
  assert.deepEqual(parseQuery("wp"), { mode: "fuzzy", terms: "wp" });
  // слэш + неизвестное слово — список команд с фильтром
  assert.deepEqual(parseQuery("/firefox"), { mode: "verbs", terms: "firefox" });
});

// --- Настраиваемый реестр: алиасы и подмена списка команд (2026-12-04). ---

test("parseQuery: '/v 40' — алиас глагола подменяет первый токен", () => {
  assert.deepEqual(parseQuery("/v 40", { aliases: { v: "vol" } }),
    { mode: "verb", verb: "vol", argsText: "40" });
  assert.deepEqual(parseQuery("/v", { aliases: { v: "vol" } }),
    { mode: "verb", verb: "vol", argsText: "" });
});

test("parseQuery: алиас не мешает обычным глаголам и fuzzy", () => {
  assert.deepEqual(parseQuery("/vol 40", { aliases: { v: "vol" } }),
    { mode: "verb", verb: "vol", argsText: "40" });
  assert.deepEqual(parseQuery("/fire", { aliases: { v: "vol" } }),
    { mode: "verbs", terms: "fire" });
  assert.deepEqual(parseQuery("nope 1", { aliases: { v: "vol" } }),
    { mode: "fuzzy", terms: "nope 1" });
});

test("parseQuery: свой глагол из opts.commands резолвится (и не виден без opts)", () => {
  const commands = REGISTRY.concat([
    { verb: "music", name: "Музыка", icon: "terminal", hint: "playerctl", args: true, keywords: [], params: true, exec: "playerctl play" },
  ]);
  assert.deepEqual(parseQuery("/music next", { commands }),
    { mode: "verb", verb: "music", argsText: "next" });
  assert.deepEqual(parseQuery("music next"), { mode: "fuzzy", terms: "music next" });
});

test("parseQuery: opts-массив = только commands (алиасов нет)", () => {
  assert.deepEqual(parseQuery("/lock", REGISTRY), { mode: "verb", verb: "lock", argsText: "" });
});
