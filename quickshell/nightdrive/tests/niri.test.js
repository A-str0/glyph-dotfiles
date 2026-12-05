"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { coversOutput } = require("../logic/niri.js");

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
