const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const source = name => fs.readFileSync(path.join(__dirname, "..", name), "utf8");

test("launcher backdrop excludes the frame battery hit item and still dismisses elsewhere", () => {
  const launcher = source("launcher/Launcher.qml");
  const frame = source("bar/Frame.qml");
  const shell = source("shell.qml");

  assert.match(launcher,
    /mask:\s*Region\s*\{\s*item:\s*backdrop\s*Region\s*\{\s*item:\s*batteryPassThrough\s*intersection:\s*Intersection\.Subtract/s);
  assert.match(launcher, /onClicked:\s*launcher\.closeRequested\(\)/);
  assert.match(frame, /Region\s*\{\s*item:\s*powerGlyph\.hitItem\s*\}/);
  assert.match(frame, /batteryHitGeometry:[\s\S]*?width:\s*powerGlyph\.hitItem\.width[\s\S]*?height:\s*powerGlyph\.hitItem\.height/);
  assert.match(shell, /batteryHitGeometry:\s*root\.batteryHitGeometryForScreen\(modelData\.name\)/);
});
