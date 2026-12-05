"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { pushHistory, removeById, markClosed, trackLive, untrackLive, countLiveCritical, findDefaultAction } = require("../logic/notifs.js");

// Фикстура-фабрика: live-слот, как его собирает Notifs.qml (trackLive).
function slot(id, critical = false) {
  return { object: { id, actions: [] }, critical };
}

// Фикстура-фабрика: запись истории, как её собирает Notifs.qml из Notification.
function entry(id, opts = {}) {
  return {
    id,
    appName: opts.appName || "app" + id,
    summary: opts.summary || "summary" + id,
    body: opts.body || "",
    critical: opts.critical || false,
    closed: opts.closed || false,
  };
}

test("pushHistory: новая запись спереди, порядок новизны сохраняется", () => {
  const a = entry(1);
  const b = entry(2);
  const out = pushHistory([a], b, 50);
  assert.equal(out.length, 2);
  assert.equal(out[0], b);
  assert.equal(out[1], a);
});

test("pushHistory: cap 50 — старейшие вытесняются, длина ровно 50", () => {
  let h = [];
  for (let i = 0; i < 55; i++) h = pushHistory(h, entry(i), 50);
  assert.equal(h.length, 50);
  assert.equal(h[0].id, 54); // свежая спереди
  assert.equal(h[49].id, 5); // старейшая из оставшихся
});

test("pushHistory: тот же id — дубль не создаётся, запись обновляется и поднимается наверх", () => {
  const a = entry(1);
  const b = entry(2);
  let h = pushHistory([a, b], entry(2, { summary: "заменённая" }), 50);
  assert.equal(h.length, 2);
  assert.equal(h[0].id, 2);
  assert.equal(h[0].summary, "заменённая");
  assert.equal(h[1], a);
});

test("pushHistory: null/undefined история — начинает с нуля", () => {
  const out = pushHistory(null, entry(1), 50);
  assert.equal(out.length, 1);
  assert.equal(out[0].id, 1);
});

test("removeById: убирает только свою запись", () => {
  const a = entry(1);
  const b = entry(2);
  const out = removeById([a, b], 1);
  assert.equal(out.length, 1);
  assert.equal(out[0], b);
});

test("removeById: нет совпадения — без потерь (dismiss после close идемпотентен)", () => {
  const a = entry(1);
  const out = removeById([a], 99);
  assert.equal(out.length, 1);
  assert.equal(out[0], a);
});

test("markClosed: ставит closed=true у своей записи, остальные не трогает", () => {
  const a = entry(1, { critical: true });
  const b = entry(2);
  const out = markClosed([a, b], 1);
  assert.equal(out.length, 2);
  assert.equal(out[0].closed, true);
  assert.equal(out[0].critical, true);
  assert.equal(out[1].closed, false);
});

test("markClosed: оригинальные объекты не мутируются (QML делегаты читают старый массив)", () => {
  const a = entry(1, { critical: true });
  markClosed([a], 1);
  assert.equal(a.closed, false);
});

test("markClosed: id отсутствует — тот же массив без копии", () => {
  const a = entry(1);
  const h = [a];
  assert.equal(markClosed(h, 99), h);
});

test("trackLive: добавляет слот по object.id, оригинальная карта не мутируется", () => {
  const obj = { id: 1 };
  const out = trackLive({}, obj, true);
  assert.equal(out[1].object, obj);
  assert.equal(out[1].critical, true);
});

test("trackLive: тот же object (replaces_id) — слот заменяется, дублей нет", () => {
  const obj = { id: 7 };
  let live = trackLive({}, obj, false);
  live = trackLive(live, obj, true);
  assert.equal(Object.keys(live).length, 1);
  assert.equal(live[7].critical, true);
});

test("untrackLive: убирает только свой слот", () => {
  let live = trackLive({}, { id: 1 }, true);
  live = trackLive(live, { id: 2 }, false);
  live = untrackLive(live, 1);
  assert.equal(Object.keys(live).length, 1);
  assert.equal(live[1], undefined);
  assert.ok(live[2]);
});

test("untrackLive: нет совпадения — тот же объект (dismiss после close идемпотентен)", () => {
  const live = trackLive({}, { id: 1 }, false);
  assert.equal(untrackLive(live, 99), live);
  assert.equal(untrackLive(null, 1), null);
});

test("countLiveCritical: считает только критичные слоты (точка до разбора)", () => {
  let live = trackLive({}, { id: 1 }, true);
  live = trackLive(live, { id: 2 }, false);
  live = trackLive(live, { id: 3 }, true);
  assert.equal(countLiveCritical(live), 2);
});

test("countLiveCritical: >50 критичных live сохраняются, даже когда история вытеснена cap'ом", () => {
  // Регрессия MINOR-находки: criticalCount по истории терял 51-е+ критичное.
  let live = {};
  let history = [];
  for (let i = 0; i < 55; i++) {
    live = trackLive(live, { id: i }, true);
    history = pushHistory(history, entry(i, { critical: true }), 50);
  }
  assert.equal(history.length, 50);
  assert.equal(countLiveCritical(live), 55);
});

test("countLiveCritical: уходит при untrack (dismiss/closeNotif гасят точку)", () => {
  let live = trackLive({}, { id: 1 }, true);
  live = untrackLive(live, 1);
  assert.equal(countLiveCritical(live), 0);
});

test("countLiveCritical: пустая/битая карта → 0", () => {
  assert.equal(countLiveCritical({}), 0);
  assert.equal(countLiveCritical(null), 0);
  assert.equal(countLiveCritical(undefined), 0);
});

test("findDefaultAction: находит action с identifier 'default'", () => {
  const actions = [{ identifier: "media-skip" }, { identifier: "default", text: "Открыть" }];
  assert.equal(findDefaultAction(actions).identifier, "default");
});

test("findDefaultAction: нет default / пусто / undefined → null", () => {
  assert.equal(findDefaultAction([{ identifier: "x" }]), null);
  assert.equal(findDefaultAction([]), null);
  assert.equal(findDefaultAction(null), null);
});

test("findDefaultAction: работает как индексный обход QList из QML (length + [i])", () => {
  // QList<Object*> в QML — array-like без методов Array; эмулируем.
  const list = { length: 2, 0: { identifier: "a" }, 1: { identifier: "default" } };
  assert.equal(findDefaultAction(list).identifier, "default");
});
