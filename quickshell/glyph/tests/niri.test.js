"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { coversOutput, focusedOutputName } = require("../logic/niri.js");

const logical = { width: 1920, height: 1200 };

test("coversOutput: focused window covering logical → true", () => {
  assert.equal(
    coversOutput({ is_focused: true, window_size: [1920, 1200] }, logical),
    true,
  );
});

test("coversOutput: not focused → false", () => {
  assert.equal(
    coversOutput({ is_focused: false, window_size: [1920, 1200] }, logical),
    false,
  );
});

test("coversOutput: smaller window [1792, 1168] → false", () => {
  assert.equal(
    coversOutput({ is_focused: true, window_size: [1792, 1168] }, logical),
    false,
  );
});

test("coversOutput: null win → false", () => {
  assert.equal(coversOutput(null, logical), false);
});

test("focusedOutputName returns the compositor-focused workspace output", () => {
  assert.equal(focusedOutputName([
    { output: "DP-2", is_focused: false },
    { output: "HDMI-A-1", is_focused: true },
  ]), "HDMI-A-1");
});

test("focusedOutputName is empty when compositor focus data is unavailable or ambiguous", () => {
  assert.equal(focusedOutputName([]), "");
  assert.equal(focusedOutputName(null), "");
  assert.equal(focusedOutputName([{ is_focused: true }]), "");
  assert.equal(focusedOutputName([
    { output: "DP-2", is_focused: true },
    { output: "HDMI-A-1", is_focused: true },
  ]), "");
});
