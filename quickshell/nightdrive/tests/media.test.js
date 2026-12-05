"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { collapsedTrackTitle } = require("../logic/media.js");

test("collapsedTrackTitle: playing track is trimmed for the pill", () => {
  assert.equal(collapsedTrackTitle(true, "  Night Drive  "), "Night Drive");
});

test("collapsedTrackTitle: paused playback does not occupy the pill", () => {
  assert.equal(collapsedTrackTitle(false, "Night Drive"), "");
});

test("collapsedTrackTitle: missing or empty title does not occupy the pill", () => {
  assert.equal(collapsedTrackTitle(true, ""), "");
  assert.equal(collapsedTrackTitle(true, null), "");
});
