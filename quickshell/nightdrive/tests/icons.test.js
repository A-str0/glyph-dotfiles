"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { cp } = require("../logic/icons.js");

// Ожидаемые codepoints сняты с assets/MaterialSymbolsRounded.codepoints —
// той же таблицы, что рендерит установленный Material Symbols Rounded.
// Имена — минимальный список из брифа T11 (план 2026-11-30-nightdrive-shell).
const EXPECTED = {
  wifi: 0xe63e,
  bluetooth: 0xe1a7,
  bolt: 0xea0b,
  music_note: 0xe405,
  battery_full: 0xe1a5,
  battery_charging_full: 0xe1a3,
  memory: 0xe322,
  hard_drive: 0xf80e,
  monitor: 0xef5b,
  search: 0xef7a,
  lock: 0xe899,
  logout: 0xe9ba,
  restart_alt: 0xf053,
  power_settings_new: 0xf8c7,
  screenshot_monitor: 0xec08,
  close: 0xe5cd,
  notifications: 0xe7f5,
  pause: 0xe034,
  play_arrow: 0xe037,
  skip_next: 0xe044,
  skip_previous: 0xe045,
  volume_up: 0xe050,
  brightness_6: 0xe3ab,
  // Q6: OSD-пилюля (bar/Osd.qml).
  volume_off: 0xe04f,
  mic: 0xe31d,
  mic_off: 0xe02b,
  brightness_high: 0xe1ac,
  check: 0xe668,
  refresh: 0xe5d5,
  arrow_back: 0xe5c4,
  arrow_forward: 0xe5c8,
  cancel: 0xe888,
  chevron_right: 0xe5cc,
  graphic_eq: 0xe1b8,
  dns: 0xe875,
  lan: 0xeb2f,
  // T14 (D5): плоский список /-команд — иконки всех листьев.
  bedtime: 0xf159,
  screenshot: 0xf056,
  screenshot_region: 0xf7d2,
  fullscreen: 0xe5d0,
  fit_screen: 0xea10,
  flip_to_front: 0xe883,
  center_focus_strong: 0xe3b4,
  aspect_ratio: 0xe85b,
  space_dashboard: 0xe66b,
  code: 0xe86f,
  // Task 19.1 (C): секция ИЗОБРАЖЕНИЕ буфера лаунчера (bar/ResultsView).
  image: 0xe3f4,
};

test("cp: каждое имя из брифа возвращает свой codepoint", () => {
  for (const [name, code] of Object.entries(EXPECTED)) {
    assert.equal(cp(name), code, name);
  }
});

test("cp: неизвестное имя кидает", () => {
  assert.throws(() => cp("nonexistent_icon"), /nonexistent_icon/);
});

test("cp: пустое имя кидает", () => {
  assert.throws(() => cp(""));
});

// T11 review minor: имена из прототипа Object не должны проходить мимо
// hasOwnProperty- guard в cp() ("constructor" без guard вернул бы функцию).
test("cp: ключи-прототипа (__proto__/constructor) кидают", () => {
  assert.throws(() => cp("constructor"), /unknown icon name: constructor/);
  assert.throws(() => cp("__proto__"), /unknown icon name: __proto__/);
  assert.throws(() => cp("toString"), /unknown icon name: toString/);
});
