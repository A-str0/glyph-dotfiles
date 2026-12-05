# Island Control Center Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Redesign the island as a balanced collapsed pill and a clearly labeled, interactive control-center panel.

**Architecture:** Keep `Island.qml` responsible for collapsed geometry and transitions; replace the overloaded `LegendRow` presentation with focused system/network/media/notification sections hosted by `IslandPanel.qml`. Reuse existing `SysInfo`, `Net`, `Bt`, `Notifs`, MPRIS player, launcher and tray services; add no new dependency or parallel state service.

**Tech Stack:** Quickshell QML/QtQuick, existing JavaScript logic tests (`node --test`), Niri IPC and existing system services.

**Spec:** `docs/superpowers/specs/2026-12-04-island-control-center.md`

## Global Constraints

- Preserve the central clock in the collapsed state and keep it centered while side content changes.
- Remove the battery percentage from the island; retain the frame battery gauge as the sole charge display.
- Show labeled RAM at left; collapsed right priority is notification count, then the current track only while the selected MPRIS player is playing, then visually empty. Never use Wi-Fi/Offline as collapsed filler. Cap/elide track title at 140 px; keep equal side widths and a geometrically centered clock.
- Expanded content uses named system, connections, media, tray and notification areas; no auto-rotating pages.
- MPRIS volume changes only when `volumeSupported && canControl`, clamped to `[0, 1]`; left click toggles playback; right click skips next; wheel never changes system volume or seeks.
- Preserve existing notification lifetime, hover pause, default action, history, Wi-Fi password flow, tray, theme and island/frame geometry.
- Do not hard-code the System Monitor executable: resolve the installed desktop application entry.

## Review Focus

- Player without volume support or control: wheel is a no-op; do not fall back to system volume. Test capability guard and bounds.
- Player without next/toggle capability: unavailable actions do not invoke MPRIS commands; preserve discoverable disabled affordance.
- No notifications / notifications arrive or expire while the panel is open: count and clear affordance remain accurate without red-dot-only meaning.
- Wi-Fi off/disconnected and Bluetooth off/no connected device: show explicit readable states rather than stale SSID/device values.
- Dynamic side content, long track titles and notification text: collapsed clock remains centered; track text elides at 140 px and panel stays within available screen geometry.

---

### Task 1: Balanced collapsed pill

**Files:**
- Modify: `bar/Island.qml`
- Test: manual Quickshell smoke check

**Interfaces:** Consumes current `SysInfo.mem`, `Net` state, `Notifs` count and clock. Keeps `Island.width`, `height`, hover transitions and `Frame.qml` geometry contract unchanged.

- [ ] Remove `batSlot` from collapsed content and `maxSlotWidth`; remove unused battery text/color presentation only if no other caller needs it.
- [ ] Make left/right slots equal-width (based on max of their implicit widths), anchor the clock to the geometric center, and keep RAM labeled (e.g. `RAM 62%`). Right-slot fallback is updated in Task 5: notifications, then playing track, otherwise visually blank.
- [ ] Run `node --test` and restart/reload Quickshell; visually check no-notification and notification states. Confirm the clock does not move when the right slot changes and battery % is absent from the island.

### Task 2: Labeled system and connections sections

**Files:**
- Modify: `bar/IslandPanel.qml`, `bar/LegendRow.qml` (or replace the row's layout in `IslandPanel.qml` without creating a new generic framework)
- Test: manual Quickshell smoke check

**Interfaces:** Reuse `SysInfo.cpu`, `SysInfo.mem`, `Net.ssid/state/rssi`, `Bt.powered/devices`; existing navigation is `launcherRequested("/wifi ")` / `launcherRequested("/bt ")` via the established host path.

- [ ] Split the current mixed legend into named System and Connections groups. System shows explicit CPU and RAM labels/percentages. Connections shows connected SSID and signal quality, plus explicit Bluetooth powered/connected state and device name; show `Off`, `Disconnected`, or `No device` rather than stale data.
- [ ] Add `Open System Monitor` as a labeled action. Resolve the installed desktop entry (`org.gnome.SystemMonitor.desktop` is present on this host) through the existing application-launch mechanism; do not invoke a guessed executable.
- [ ] Make Wi-Fi/Bluetooth groups visibly interactive and route clicks to the existing `/wifi` and `/bt` launcher flows; retain existing notification-slot behavior.
- [ ] Run `node --test`, cold-restart Quickshell and smoke-check connected/disconnected/off states plus System Monitor launch and panel sizing.

### Task 3: Media card interactions

**Files:**
- Modify: `bar/LegendRow.qml` or a focused media component only if the existing component cannot express the approved layout cleanly
- Test: `tests/media.test.js` (pure helper coverage only if non-trivial calculations are extracted); manual live MPRIS smoke check

**Interfaces:** Current player selection remains `players.find(p => p.isPlaying) || players[0] || null`. MPRIS exposes `volume`, `volumeSupported`, `canControl`, `canTogglePlaying`, and `canGoNext`.

- [ ] Present the current media item in a distinct card with visible mouse-action hints and capability-aware play/pause and next controls.
- [ ] Left click toggles play/pause only if `canTogglePlaying`; right click invokes next only if `canGoNext`.
- [ ] Wheel adjusts only player volume by 0.05 per notch when `volumeSupported && canControl`, clamps to `[0,1]`, and shows the resulting percentage. If unsupported, wheel is a no-op; no seek or system-volume fallback.
- [ ] Verify by reading actual MPRIS capabilities and live testing a supported player; test unsupported/null-player and lower/upper bounds if calculation logic is extracted. Run full `node --test`.

### Task 4: Notifications, tray and integrated polish

**Files:**
- Modify: `bar/IslandPanel.qml`, `bar/NotifExpand.qml`, and `bar/LegendRow.qml` as needed
- Test: manual Quickshell smoke checks

**Interfaces:** Preserve `Notifs` history/default action/dismiss behavior and `TrayDock` API; preserve `IslandPanel.notifsOpen` and `notifSlot` contract with `Island.qml`.

- [ ] Replace unexplained red-dot and icon-only clear presentation with a labeled notification count, labeled clear action, and explicit section heading; preserve history expansion and default/dismiss actions.
- [ ] Keep the existing tray accessible and visually separate from notifications; ensure notification slot/expanded-card state still fits the redesigned panel.
- [ ] Verify keyboard focus/hover affordances for all new interactive areas and check readable contrast, no clipping, stable centering, and panel dimensions on the 1920×1200 display.
- [ ] Run `node --test`, cold-restart `qs -c nightdrive`, verify no QML errors, `niri validate`, test Mod+D is unaffected, and exercise incoming/expired/cleared notifications, Wi-Fi password flow, tray, media controls and System Monitor action.

### Task 5: Collapsed now-playing fallback

**Files:**
- Modify: `logic/media.js`, `bar/LegendRow.qml`, `bar/IslandPanel.qml`, `bar/Island.qml`
- Test: `tests/media.test.js`; manual QML smoke for layout

**Interfaces:** Reuse `LegendRow.player` (playing player first, otherwise first MPRIS player); expose only its collapsed track label through `IslandPanel`. `Notifs.liveCount` remains the higher-priority right-slot value.

- [x] Write tests for a playing track title (trimmed and returned), paused/no-player/empty title (empty string), then run `node --test tests/media.test.js` to confirm the new assertions fail.
- [x] Implement a small pure `logic/media.js` helper receiving the playing state and track title; return a trimmed title only while playing. Bind the QML helper arguments directly to `player.isPlaying` and `player.trackTitle` so property changes remain reactive; expose the result from `LegendRow` through `IslandPanel`.
- [x] In `Island.qml`, show notification icon/count when `Notifs.liveCount > 0`; otherwise show `music_note` + elided title only when a playing track label exists; otherwise hide the right content. Cap text width at 140 px, and compute `maxSlotWidth` from RAM versus visible right content so the clock remains centered and empty state stays balanced. Do not add collapsed click behavior.
- [x] Run helper and full tests; cold-restart `qs -c nightdrive`, inspect no-track/notification states and centered clock, `git diff --check`, and `niri validate`.
