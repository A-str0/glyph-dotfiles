const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const source = name => fs.readFileSync(path.join(__dirname, "..", name), "utf8");

test("launcher uses one undimmed rail-attached surface with a six-row viewport", () => {
  const launcher = source("launcher/Launcher.qml");
  const backdrop = launcher.match(/Rectangle\s*\{\s*id: backdrop[\s\S]*?\n    \}/)?.[0];
  const surface = launcher.match(/Shape\s*\{\s*id: surface[\s\S]*?\n        \}/)?.[0];

  assert.ok(backdrop, "backdrop input target remains present");
  assert.match(backdrop, /color:\s*"transparent"/);
  assert.doesNotMatch(backdrop, /opacity:\s*0\.6/);
  assert.ok(surface, "panel surface remains present");
  assert.match(surface, /anchors\.fill:\s*parent/);
  assert.match(surface, /fillColor:\s*Theme\.ink/);
  assert.match(surface, /PathQuad \{ x: surface\.width; y: surface\.rail \+ surface\.shoulder/);
  assert.match(surface, /PathQuad \{ x: -surface\.shoulder; y: surface\.rail/);
  assert.match(launcher, /readonly property int panelWidth: 314/);
  assert.match(launcher, /readonly property int rowHeight: 30/);
  assert.match(launcher, /readonly property int maxVisibleRows: 6/);
  assert.match(launcher, /launcher\.maxVisibleRows \* launcher\.rowHeight/);
  assert.match(launcher, /id: footerHints[\s\S]*?height: results\.count > 0 \? 24 : 0\s+visible: height > 0/);
  assert.match(launcher, /positionViewAtIndex\(results\.currentIndex, ListView\.Contain\)/);
});

test("launcher selection is muted and keeps row activation without a neon outline", () => {
  const results = source("launcher/ResultsView.qml");

  assert.match(results, /color: selected \? Qt\.alpha\(Theme\.paper, 0\.08\)/);
  assert.match(results, /visible: result\.selected\s+color: Theme\.steel/);
  assert.doesNotMatch(results, /Theme\.neon|border\.width/);
  assert.match(results, /TapHandler\s*\{\s*onTapped: result\.activated\(\)\s*\}/);
});
