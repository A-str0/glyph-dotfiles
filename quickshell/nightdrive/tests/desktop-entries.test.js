"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { findDesktopEntry } = require("../logic/desktop-entries.js");

test("findDesktopEntry resolves a .desktop ID against the launcher catalogue", () => {
  const entry = { id: "org.gnome.SystemMonitor", name: "System Monitor" };
  assert.equal(findDesktopEntry([entry], "org.gnome.SystemMonitor.desktop"), entry);
});

test("findDesktopEntry accepts a catalogue ID containing a path and suffix", () => {
  const entry = { id: "/usr/share/applications/org.gnome.SystemMonitor.desktop" };
  assert.equal(findDesktopEntry([entry], "org.gnome.SystemMonitor.desktop"), entry);
});

test("findDesktopEntry rejects malformed catalogues and missing IDs", () => {
  assert.equal(findDesktopEntry(null, "org.gnome.SystemMonitor.desktop"), null);
  assert.equal(findDesktopEntry([null, { id: "other.desktop" }], "org.gnome.SystemMonitor.desktop"), null);
  assert.equal(findDesktopEntry([{ id: "org.gnome.SystemMonitor" }], ""), null);
});
