const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { reconcileScreens } = require("../logic/screen-state.js");

test("reconcileScreens preserves live selection and per-screen geometry", () => {
  const island = { left: { width: 320 }, right: { width: 360 } };
  const battery = { left: { width: 216 }, right: { width: 216 } };
  const result = reconcileScreens(["left", "right"], "right", island, battery);

  assert.equal(result.launcherScreenName, "right");
  assert.deepEqual(result.islandGeometryByScreen, island);
  assert.deepEqual(result.batteryHitGeometryByScreen, battery);
});

test("reconcileScreens selects a surviving screen and prunes removed geometry", () => {
  const result = reconcileScreens(
    ["right"],
    "removed",
    { removed: { width: 320 }, right: { width: 360 } },
    { removed: { width: 120 }, right: { width: 216 } },
  );

  assert.equal(result.launcherScreenName, "right");
  assert.deepEqual(result.islandGeometryByScreen, { right: { width: 360 } });
  assert.deepEqual(result.batteryHitGeometryByScreen, { right: { width: 216 } });
});

test("reconcileScreens leaves an unresolved selection empty and handles no outputs", () => {
  assert.equal(reconcileScreens(["left"], "", {}, {}).launcherScreenName, "");
  assert.equal(reconcileScreens([], "removed", {}, {}).launcherScreenName, "");
});

test("shell reselects and focuses a surviving launcher when a screen disappears", () => {
  const root = path.join(__dirname, "..");
  const shell = fs.readFileSync(path.join(root, "shell.qml"), "utf8");
  const launcher = fs.readFileSync(path.join(root, "launcher/Launcher.qml"), "utf8");

  assert.match(shell, /function onScreensChanged\(\)\s*\{\s*root\.reconcileScreenState\(\);\s*\}/);
  assert.match(shell, /root\.launcherFocusRequested\(root\.launcherScreenName\)/);
  assert.match(shell, /launcherInstance\.focusLauncherInput\(\)/);
  assert.match(launcher,
    /function focusLauncherInput\(\)\s*\{[\s\S]*?passwordInput\.forceActiveFocus\(\);[\s\S]*?searchInput\.forceActiveFocus\(\);/);
});
