"use strict";

const { readFileSync } = require("node:fs");
const path = require("node:path");
const { test } = require("node:test");
const assert = require("node:assert/strict");

const source = readFileSync(path.join(__dirname, "../bar/PowerGlyph.qml"), "utf8");

// Test fixture for the QML width binding; no host battery or production setting is changed.
const nominalTrackWidth = 216;
function trackWidth(width, centerGap) {
  return Math.min(nominalTrackWidth, Math.max(0, width - Math.max(0, centerGap) - 24));
}

function legacyGeometry(width, centerGap, charge) {
  const railWidth = Math.min(108, Math.max(0, (width - centerGap) / 2 - 12));
  const segmentWidth = Math.max(0, (railWidth - 12) / 5);
  return ["left", "right"].flatMap(side => Array.from({ length: 5 }, (_, step) => {
    const offset = centerGap / 2 + 12 + step * (segmentWidth + 3);
    const x = width / 2 + (side === "left" ? -offset - segmentWidth : offset);
    const level = Math.max(0, Math.min(1, charge * 5 - step));
    const fillWidth = segmentWidth * level;
    return { side, step, x, segmentWidth, level, fillWidth,
      fillX: side === "left" ? x + segmentWidth - fillWidth : x };
  }));
}

test("baseline: legacy geometry mirrored charge at 0%, 50% and 100%", () => {
  // Prior QML formulas at width=1920, centerGap=42: rail=108px, segment=19.2px.
  const zero = legacyGeometry(1920, 42, 0);
  const half = legacyGeometry(1920, 42, 0.5);
  const full = legacyGeometry(1920, 42, 1);
  assert.ok(zero.every(segment => segment.fillWidth === 0));
  assert.deepEqual(half.map(segment => segment.fillWidth),
    [19.2, 19.2, 9.6, 0, 0, 19.2, 19.2, 9.6, 0, 0]);
  assert.ok(full.every(segment => segment.fillWidth === 19.2));
  for (const geometry of [zero, half, full]) {
    for (let step = 0; step < 5; step++) {
      const left = geometry[step];
      const right = geometry[step + 5];
      assert.ok(Math.abs(left.x - (1920 - right.x - left.segmentWidth)) < 1e-9);
      assert.equal(left.fillWidth, right.fillWidth);
      assert.ok(Math.abs(left.fillX - (1920 - right.fillX - left.fillWidth)) < 1e-9);
    }
  }
});

test("PowerGlyph has one centered continuous track with left-to-right fill", () => {
  assert.match(source, /readonly property real nominalTrackWidth: 216/);
  assert.match(source, /readonly property real trackWidth: Math\.min\(nominalTrackWidth,\s*Math\.max\(0, width - Math\.max\(0, centerGap\) - 24\)\)/);
  assert.match(source, /Rectangle \{\s*id: track[\s\S]*?anchors\.horizontalCenter: parent\.horizontalCenter[\s\S]*?width: root\.trackWidth/);
  assert.match(source, /Rectangle \{\s*id: fill\s*x: 0\s*width: track\.width \* root\.charge/);
  assert.match(source, /color: Qt\.rgba\(Theme\.steel\.r, Theme\.steel\.g, Theme\.steel\.b, 0\.5\)/);
  assert.doesNotMatch(source, /Repeater\s*\{\s*model:\s*10/);
});

test("charge fixture: 0%, 50% and 100% fill 0, half and all of the track", () => {
  const width = trackWidth(1920, 42);
  assert.equal(width, nominalTrackWidth);
  for (const [charge, expected] of [[0, 0], [0.5, width / 2], [1, width]]) {
    assert.equal(width * charge, expected);
  }
  assert.match(source, /width: track\.width \* root\.charge/);
});

test("track width is capped to available space and never negative", () => {
  assert.equal(trackWidth(1920, 42), 216);
  assert.equal(trackWidth(200, 40), 136);
  assert.equal(trackWidth(20, 40), 0);
  assert.equal(trackWidth(20, -5), 0);
  assert.ok([1920, 200, 20].every(width => trackWidth(width, 40) >= 0));
});

test("unavailable battery or hidden frame has no hover hit region", () => {
  assert.match(source, /readonly property bool available: battery !== null && battery\.isPresent && battery\.isLaptopBattery/);
  assert.match(source, /readonly property bool hovered: available && hit\.containsMouse && !frameHidden/);
  assert.match(source, /visible: available/);
  assert.match(source, /width: root\.available && !root\.frameHidden \? root\.trackWidth : 0/);
  assert.match(source, /height: width > 0 \? parent\.height : 0/);
});

test("hover percentage, low-battery tint and plug-in pulse remain bound to existing behavior", () => {
  assert.match(source, /readonly property color litColor: charge < 0\.2 && !plugged \? Theme\.blood : Theme\.neon/);
  assert.match(source, /onPluggedChanged: if \(ready && plugged && available && !frameHidden\) chargePulse\.restart\(\)/);
  assert.match(source, /Math\.round\(root\.charge \* 100\) \+ "%"/);
  assert.match(source, /shown: root\.hovered/);
  assert.match(source, /visible: chargePulse\.running && !root\.frameHidden/);
});
