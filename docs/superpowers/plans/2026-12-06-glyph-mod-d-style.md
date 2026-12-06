# Glyph Mod+D Style Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the running launcher match the approved static mockup at `/tmp/glyph-mod-d-mockup.png`, not just attach the old list to the island.

**Architecture:** Keep the selected-output launcher and its input mask. Render search and results on a single rail-attached Glyph surface using the native frame/tab contour and theme; the full-screen backdrop remains an input target only.

**Tech Stack:** Quickshell, QML, Node test runner, Niri.

**Spec:** Approved mockup (above): one continuous dark panel, no visible backdrop or neon outlines, six compact rows maximum in the viewport, additional rows scroll, muted row selection, search usable instantly. No change to commands, keys, monitor selection or battery.

## Review Focus

- No seam between the panel and frame at normal UI scale; search has room for its placeholder.
- `/wp`, Wi-Fi password and no-results states fit or scroll without inaccessible controls.
- Keyboard selection stays visible past the first six rows.
- Transparent backdrop still dismisses on outside click and passes battery hover.

### Task 1: Replace launcher presentation

- [ ] Capture the current launcher and native expanded island in a test instance as baseline. Use `quickshell/glyph/bar/Frame.qml` and `quickshell/glyph/bar/Island.qml` as the reference for upper shoulders, lower radius, ink and type.
- [ ] In `quickshell/glyph/launcher/Launcher.qml`, replace the independently filled/bordered header and body with one surface. Start near 314px wide as shown in the mockup, cap width and height to available space, leave the backdrop transparent without removing its MouseArea/mask, and keep search focus independent of reveal animation. Constrain the result list viewport to six rows; preserve selection scrolling and specialized states.
- [ ] In `quickshell/glyph/launcher/ResultsView.qml`, use a muted selected-row fill and small marker instead of a neon perimeter. Retain text/icon contents and delegate actions. Exercise the review focus cases.
- [ ] Run `node --test quickshell/glyph/tests/*.test.js`, `git diff --check`, and lint changed QML. Capture the running result beside the mockup in an isolated test config. If a capture cannot be produced, report why; do not substitute lint for visual approval.
- [ ] Present the capture to the user before any live config change. Keep battery and current live deployment untouched.
