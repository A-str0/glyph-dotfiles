"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

// D5 (task 14): MRU лаунчера — чистые функции над { id: { n: count, t: lastTs } }.
// load(text)/save(map) — края FileView (~/.local/state/nightdrive/launcher-mru.json):
// QML-сторона читает текст файла и скармливает load(), пишет через save().
const { load, save, record, sortList } = require("../logic/mru.js");

// --- load: JSON-текст состояния → map; битое/чужое — {} (шелл не падает). ---

test("load: валидный JSON → map { id: { n, t } }", () => {
  assert.deepEqual(
    load('{"lock":{"n":2,"t":100},"reboot":{"n":1,"t":50}}'),
    { lock: { n: 2, t: 100 }, reboot: { n: 1, t: 50 } },
  );
});

test("load: пустая строка и не-строка → {}", () => {
  assert.deepEqual(load(""), {});
  assert.deepEqual(load(null), {});
  assert.deepEqual(load(undefined), {});
  assert.deepEqual(load(42), {});
});

test("load: битый JSON → {}", () => {
  assert.deepEqual(load("{nope"), {});
  assert.deepEqual(load('{"lock":'), {});
});

test("load: JSON не-объекта (массив/строка/число/null) → {}", () => {
  assert.deepEqual(load("[]"), {});
  assert.deepEqual(load('"x"'), {});
  assert.deepEqual(load("42"), {});
  assert.deepEqual(load("null"), {});
});

test("load: записи без конечных чисел n и t отбрасываются, лишние поля срезаются", () => {
  assert.deepEqual(
    load('{"a":{"n":1},"b":{"n":1,"t":5},"c":{"n":"x","t":5},"d":{"n":1,"t":5,"x":9},"e":[1]}'),
    { b: { n: 1, t: 5 }, d: { n: 1, t: 5 } },
  );
});

test("load: ключ __proto__ не проходит (защита от прото-загрязнения)", () => {
  const map = load('{"__proto__":{"n":9,"t":9},"lock":{"n":1,"t":1}}');
  assert.deepEqual(map, { lock: { n: 1, t: 1 } });
  assert.equal(Object.getPrototypeOf(map), Object.prototype);
});

// --- save: map → JSON-строка; round-trip с load. ---

test("save: map → JSON в формате { id: { n, t } }", () => {
  assert.equal(save({ lock: { n: 2, t: 100 } }), '{"lock":{"n":2,"t":100}}');
});

test("save: пустой и null-map → '{}'", () => {
  assert.equal(save({}), "{}");
  assert.equal(save(null), "{}");
});

test("save/load: round-trip сохраняет данные", () => {
  const map = { lock: { n: 3, t: 10 }, "ws-4": { n: 1, t: 20 } };
  assert.deepEqual(load(save(map)), map);
});

// --- record: запуск увеличивает счётчик, вход не мутируется. ---

test("record: первый запуск → { n: 1, t: ts }", () => {
  assert.deepEqual(record({}, "lock", 100), { lock: { n: 1, t: 100 } });
});

test("record: повторный запуск → n+1, t обновляется", () => {
  assert.deepEqual(record({ lock: { n: 1, t: 100 } }, "lock", 250), {
    lock: { n: 2, t: 250 },
  });
});

test("record: другие записи сохраняются, вход не мутируется", () => {
  const before = { lock: { n: 1, t: 100 }, reboot: { n: 5, t: 7 } };
  const after = record(before, "ws-3", 300);
  assert.deepEqual(before, { lock: { n: 1, t: 100 }, reboot: { n: 5, t: 7 } });
  assert.deepEqual(after, {
    lock: { n: 1, t: 100 },
    reboot: { n: 5, t: 7 },
    "ws-3": { n: 1, t: 300 },
  });
});

test("record: null/undefined-map → работает как пустой", () => {
  assert.deepEqual(record(null, "lock", 1), { lock: { n: 1, t: 1 } });
});

test("record: не-конечный ts → t: 0", () => {
  assert.deepEqual(record({}, "lock", undefined), { lock: { n: 1, t: 0 } });
  assert.deepEqual(record({}, "lock", NaN), { lock: { n: 1, t: 0 } });
});

// --- sortList: n desc, tie → t desc, остальное — текущий порядок. ---

const idOf = x => x;

test("sortList: по n по убыванию", () => {
  const map = { a: { n: 1, t: 1 }, b: { n: 3, t: 1 }, c: { n: 2, t: 1 } };
  assert.deepEqual(sortList(["a", "b", "c"], map, idOf), ["b", "c", "a"]);
});

test("sortList: равный n → по t по убыванию", () => {
  const map = { a: { n: 2, t: 10 }, b: { n: 2, t: 30 }, c: { n: 2, t: 20 } };
  assert.deepEqual(sortList(["a", "b", "c"], map, idOf), ["b", "c", "a"]);
});

test("sortList: неизвестные id (n=0) идут после известных, сохраняя порядок", () => {
  const map = { b: { n: 1, t: 1 } };
  assert.deepEqual(sortList(["x", "b", "y", "z"], map, idOf), ["b", "x", "y", "z"]);
});

test("sortList: у всех нули → исходный порядок (стабильность)", () => {
  assert.deepEqual(sortList(["c", "a", "b"], {}, idOf), ["c", "a", "b"]);
});

test("sortList: равные n и t → исходный порядок", () => {
  const map = { a: { n: 2, t: 5 }, b: { n: 2, t: 5 }, c: { n: 2, t: 5 } };
  assert.deepEqual(sortList(["c", "a", "b"], map, idOf), ["c", "a", "b"]);
});

test("sortList: null-map → исходный порядок", () => {
  assert.deepEqual(sortList(["a", "b"], null, idOf), ["a", "b"]);
});

test("sortList: не-массив → []", () => {
  assert.deepEqual(sortList(null, {}, idOf), []);
  assert.deepEqual(sortList(undefined, {}, idOf), []);
});

test("sortList: idFn применяется к элементам", () => {
  const map = { "ws-2": { n: 5, t: 1 }, "ws-1": { n: 1, t: 1 } };
  const items = [{ id: "ws-1" }, { id: "ws-2" }];
  assert.deepEqual(sortList(items, map, leaf => leaf.id), [{ id: "ws-2" }, { id: "ws-1" }]);
});

test("sortList: вход не мутируется", () => {
  const items = ["a", "b", "c"];
  const map = { a: { n: 1, t: 1 } };
  sortList(items, map, idOf);
  assert.deepEqual(items, ["a", "b", "c"]);
});
