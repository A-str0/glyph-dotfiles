"use strict";

const { readFileSync } = require("node:fs");
const path = require("node:path");
const { test } = require("node:test");
const assert = require("node:assert/strict");

const source = readFileSync(path.join(__dirname, "../bar/PowerGlyph.qml"), "utf8");
const frameSource = readFileSync(path.join(__dirname, "../bar/Frame.qml"), "utf8");
const qmldir = readFileSync(path.join(__dirname, "../bar/qmldir"), "utf8");

// Test fixture for the QML width binding; no host battery or production setting is changed.
const maxTrackWidth = 216;
function trackWidth(width) {
  return Math.max(0, Math.min(maxTrackWidth, width - 24));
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
  assert.match(source, /readonly property real trackWidth: Math\.max\(0, Math\.min\(216, width - 24\)\)/);
  assert.doesNotMatch(source, /centerGap/);
  assert.match(source, /Rectangle \{\s*id: track[\s\S]*?anchors\.horizontalCenter: parent\.horizontalCenter[\s\S]*?width: root\.trackWidth/);
  assert.match(source, /Rectangle \{\s*id: fill\s*x: 0\s*width: track\.width \* root\.charge/);
  assert.match(source, /color: Qt\.rgba\(Theme\.steel\.r, Theme\.steel\.g, Theme\.steel\.b, 0\.5\)/);
  assert.doesNotMatch(source, /Repeater\s*\{\s*model:\s*10/);
});

test("Frame keeps the battery centered on the bottom lane and removes workspace dots", () => {
  const powerGlyph = frameSource.match(/PowerGlyph\s*\{([\s\S]*?)\n    \}/)?.[1];
  assert.ok(powerGlyph);
  assert.match(powerGlyph, /anchors\.horizontalCenter: parent\.horizontalCenter/);
  assert.match(powerGlyph, /anchors\.bottom: parent\.bottom/);
  assert.doesNotMatch(powerGlyph, /centerGap/);
  assert.doesNotMatch(frameSource, /WorkspaceDots\s*\{/);
  assert.doesNotMatch(qmldir, /WorkspaceDots/);
});

test("charge fixture: 0%, 50% and 100% fill 0, half and all of the track", () => {
  const width = trackWidth(1920);
  assert.equal(width, maxTrackWidth);
  for (const [charge, expected] of [[0, 0], [0.5, width / 2], [1, width]]) {
    assert.equal(width * charge, expected);
  }
  assert.match(source, /width: track\.width \* root\.charge/);
});

test("track width respects its cap, narrow bounds and nonnegative floor", () => {
  assert.equal(trackWidth(1920), 216);
  assert.equal(trackWidth(240), 216);
  assert.equal(trackWidth(200), 176);
  assert.equal(trackWidth(24), 0);
  assert.equal(trackWidth(20), 0);
  assert.ok([1920, 240, 200, 24, 20].every(width => trackWidth(width) >= 0));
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
