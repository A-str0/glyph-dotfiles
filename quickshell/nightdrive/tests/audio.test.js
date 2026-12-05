"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");
const { parseWpctlVolume } = require("../logic/audio.js");

test("wpctl volume: plain output", () => {
  assert.deepEqual(parseWpctlVolume("Volume: 0.70"), { ok: true, value: 0.7, muted: false });
});

test("wpctl volume: muted output keeps volume value", () => {
  assert.deepEqual(parseWpctlVolume("Volume: 0.70 [MUTED]"), { ok: true, value: 0.7, muted: true });
});

test("wpctl volume: trailing newline tolerated", () => {
  assert.deepEqual(parseWpctlVolume("Volume: 0.45\n"), { ok: true, value: 0.45, muted: false });
});

test("wpctl volume: zero is valid data, not a failure", () => {
  assert.deepEqual(parseWpctlVolume("Volume: 0.00"), { ok: true, value: 0, muted: false });
});

test("wpctl volume: overdrive clamps to 1", () => {
  assert.equal(parseWpctlVolume("Volume: 1.53").value, 1);
});

test("wpctl volume: integer volume", () => {
  assert.deepEqual(parseWpctlVolume("Volume: 1"), { ok: true, value: 1, muted: false });
});

test("wpctl volume: empty output fails", () => {
  assert.equal(parseWpctlVolume("").ok, false);
  assert.equal(parseWpctlVolume("   \n").ok, false);
});

test("wpctl volume: foreign output fails", () => {
  assert.equal(parseWpctlVolume("error: no default sink").ok, false);
  assert.equal(parseWpctlVolume("Volume: abc").ok, false);
  assert.equal(parseWpctlVolume("Volume: -0.5").ok, false);
});

test("wpctl volume: non-string input fails", () => {
  assert.equal(parseWpctlVolume(null).ok, false);
  assert.equal(parseWpctlVolume(undefined).ok, false);
});

test("wpctl volume: muted flag survives a broken number", () => {
  const res = parseWpctlVolume("Volume: [MUTED]");
  assert.equal(res.ok, false);
  assert.equal(res.muted, true);
});
