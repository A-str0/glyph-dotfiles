# Minimal Expanded Island Panel Implementation Plan

> **For implementation:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebuild the expanded island panel to show only time, CPU, RAM, tray, and notifications.

**Architecture:** Implement the status strip and live-notification preview as small QtQuick components with injectable values/styles so their rendering can be tested independently. Compose those with the existing tray and notification-history components in a fresh `IslandPanel.qml`; keep collapsed state and shared service contracts intact.

**Tech Stack:** Quickshell 0.3.2, QML/QtQuick, Node.js built-in test runner.

**Spec:** `/home/magesty_/.config/quickshell/nightdrive/docs/superpowers/specs/2026-12-05-minimal-island-panel-design.md`

## Global Constraints

- Expanded panel shows only time, CPU/RAM, system tray, and notifications.
- Keep incoming notification lifetime/preview/history/actions, tray activation/menu/overflow, island geometry, hover expansion/collapse, and transition timing.
- Do not redesign the collapsed pill, outer island/frame, launcher, or shell-wide behavior.
- Keep network/Bluetooth/MPRIS services used elsewhere, including the collapsed pill's playing-track fallback.
- Add no dependencies or controls.

## Review Focus

- Known time and non-integer CPU/RAM inputs render as `hh:mm`, `CPU N%`, and `RAM N%` (Task 1 Qt Quick Test).
- Multiline/critical incoming notifications render readable preview text and retain the critical marker (Task 1 Qt Quick Test; Task 2 Quickshell smoke).
- An active incoming notification does not hide a non-empty tray; empty tray/notification states still leave the status strip visible (Task 2 Quickshell smoke).
- Notification count, Clear all, history disclosure, default action, dismiss, and Escape remain intact (existing `tests/notifs.test.js`; Task 2 Quickshell smoke).
- Collapsed time/RAM and MPRIS track-title fallback, plus network/Bluetooth launcher commands, remain available (existing `tests/media.test.js`; Task 2 source/caller check and Quickshell smoke).

---

### Task 1: Testable status and live-preview components

**Files:**
- Create: `bar/StatusRow.qml`
- Create: `bar/NotificationPreview.qml`
- Modify: `bar/qmldir`
- Create: `tests/qml/IslandPanelComponentsTest.qml`

**Interfaces:**
- `StatusRow` consumes `clockDate: date`, `cpuPercent: real`, and `ramPercent: real`; exposes child `Text` objects named `timeLabel`, `cpuLabel`, and `ramLabel`. It accepts `paper: color`, `steel: color`, `displayFont: string`, `fontNumberWeight: int`, and `fontLabelWeight: int` so it imports only QtQuick.
- `NotificationPreview` consumes a notification object shaped like `Notifs.history` entries (`appName`, `summary`, `body`, `critical`); it accepts `paper: color`, `steel: color`, `blood: color`, `backgroundColor: color`, `borderColor: color`, `displayFont: string`, `fontNumberWeight: int`, and `fontLabelWeight: int`, and exposes `Text` objects `appLabel`, `summaryLabel`, and `bodyLabel`, plus critical marker object `criticalMarker`.

- [x] **Step 1: Write failing QML behavior tests**
  - Use `Qt.createComponent(Qt.resolvedUrl("../../bar/StatusRow.qml"))` and the same pattern for `NotificationPreview.qml`, so the test file compiles before either component file exists.
  - Assert a fixed local date renders `17:42`, CPU `12.6` renders `CPU 13%`, and RAM `61.4` renders `RAM 61%`; changing CPU to `0` renders `CPU 0%`.
  - Assert a critical notification with app name `Player` and body `first line\nsecond line` renders app label `Player`, summary `Track ended`, body `first line second line`, and a visible `criticalMarker`.
- [x] **Step 2: Verify RED**
  - Run `QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -import /usr/lib/qt6/qml -input tests/qml/IslandPanelComponentsTest.qml -silent`.
  - Expected: behavioral assertions fail because both component URLs are unavailable (the QML test itself compiles).
- [x] **Step 3: Implement the two QtQuick components and register them in `bar/qmldir`**
  - Preserve Night Drive visual roles via the exact injected theme properties; status formatting uses `Qt.formatDateTime(clockDate, "hh:mm")` and `Math.round`.
  - Preview body replaces line breaks with spaces, retains two-line elision, and marks critical entries with an object named `criticalMarker`.
- [x] **Step 4: Verify GREEN**
  - Rerun the Qt Quick Test command above; expected: all component behavior tests pass.

### Task 2: Rebuild expanded panel and preserve shared behavior

**Files:**
- Modify: `bar/IslandPanel.qml`
- Modify: `bar/Island.qml`
- Modify: `bar/TrayDock.qml`
- Modify: `bar/Frame.qml`
- Modify: `shell.qml`
- Modify: `bar/qmldir`
- Delete: `bar/SystemConnections.qml`
- Delete: `bar/LegendRow.qml`

**Interfaces:**
- `IslandPanel.clockDate: date` is bound to the existing `SystemClock.date` in `Island.qml`.
- `IslandPanel.collapsedTrackTitle: string` remains data-only, selecting the playing MPRIS player first, then the first player, and using `MediaLogic.collapsedTrackTitle`.
- Keep `IslandPanel.notifsOpen`, `hasNotifications`, `notifSlot`, geometry via `implicitWidth/implicitHeight`, and the existing `Island` notification timers/state contract.
- Keep the root `ShellRoot.launcherRequested` IPC signal; remove only the now-unused Wi-Fi/Bluetooth `IslandPanel → Island → Frame` forwarding chain.

- [x] **Step 1: Rebuild `IslandPanel.qml` into three zones**
  - Status row: the existing `SystemClock.date`, plus CPU/RAM values from `SysInfo`.
  - Tray row: keep `TrayDock` actions/overflow; remove its `notifActive` visibility gate so the tray remains available while the live preview is displayed.
  - Notifications: place `notifSlot` in `NotificationPreview`; retain notification count/Clear all and existing `NotifExpand` disclosure/actions.
  - Remove expanded Wi-Fi/Bluetooth, System Monitor, media controls/progress/actions, and `Net.refresh`/`Bt.refresh` from this panel.
- [x] **Step 2: Preserve collapsed and shell wiring**
  - Bind the existing `SystemClock.date` to `IslandPanel.clockDate`; retain data-only collapsed track-title behavior.
  - Remove obsolete panel-specific launcher signals/handlers from `Island.qml` and `bar/Frame.qml`, and remove the matching `Frame` handler from `shell.qml`; retain the root IPC signal and launcher services.
  - Keep the existing notification lifetime, preview timer, hover/collapse animation, and geometry contracts.
- [ ] **Step 3: Verify integration**
  - [x] Run `/usr/lib/qt6/bin/qmllint -I /usr/lib/qt6/qml -I . shell.qml bar/Island.qml bar/IslandPanel.qml bar/StatusRow.qml bar/NotificationPreview.qml bar/TrayDock.qml bar/NotifExpand.qml bar/Frame.qml` (only known Quickshell metadata/pre-existing warnings remain).
  - [x] Run Node caller tests and `rg` all callers of retired signals/components; no stale QML caller remains.
  - [x] Hot-reload the actual Quickshell config; latest log ends `Configuration Loaded`.
  - [x] Fix width overflow reported by the user (m00857): panel uses max intrinsic row widths; `notificationsHeader.naturalWidth` is independent of panel width.
  - [ ] Cold-start and visually inspect empty, incoming-notification, tray/overflow, and expanded-history states. Expanded state could not be re-captured without pointer injection; the available compositor screenshot captured only the collapsed pill.
  - Note: standalone `qmltestrunner` cannot load full `IslandPanel` because the environment lacks Quickshell's embedded `Quickshell.Io` plugin (`module "Quickshell.Io" plugin "quickshell-ioplugin" not found`); use Qt Quick tests for the two isolated components and real Quickshell smoke for integration.

### Task 3: Remove obsolete panel-only helpers and update docs

**Files:**
- Modify: `services/SysInfo.qml`
- Modify: `logic/sysinfo.js`
- Modify: `tests/sysinfo.test.js`
- Modify: `logic/media.js`
- Modify: `tests/media.test.js`
- Modify: `logic/icons.js`
- Modify: `services/Net.qml` (comment only)
- Modify: `services/Notifs.qml` (comments only)
- Modify: `README.md`

**Interfaces:**
- Keep `cpuPercent`, `memPercent`, and `collapsedTrackTitle`; remove only CPU graph history and media-control helpers no longer used by the expanded panel.
- Leave notification history helpers in `logic/notifs.js` and notification UI in `bar/NotifExpand.qml` untouched.

- [x] **Step 1: Remove only orphaned UI helpers/tests**
  - Remove `SysInfo.cpuHistory` and its `logic/sysinfo.js:pushHistory` update/helper/tests; keep `/proc` parsers and their malformed-input coverage.
  - Remove `progressFrac` and `stepPlayerVolume` from `logic/media.js` and their tests; keep and test `collapsedTrackTitle`.
  - Fix stale `logic/icons.js` comments referencing the retired `LegendRow` media UI; do not remove icon mappings without checking all callers.
- [x] **Step 2: Update README expanded-panel description and component map**
  - Document only time/CPU/RAM, tray, and notifications in the expanded panel; remove the retired `LegendRow`/`SystemConnections` descriptions.
- [ ] **Step 3: Run final verification**
  - [x] `QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -import /usr/lib/qt6/qml -input tests/qml/IslandPanelComponentsTest.qml -silent` (4/4).
  - [x] `node --test tests/` (246/246).
  - [x] `/usr/lib/qt6/bin/qmllint -I /usr/lib/qt6/qml -I . shell.qml bar/Island.qml bar/IslandPanel.qml bar/StatusRow.qml bar/NotificationPreview.qml bar/TrayDock.qml bar/NotifExpand.qml bar/Frame.qml` (known Quickshell metadata warnings only).
  - [x] `niri validate` (`config is valid`).
  - [x] `git diff --check` (clean).
  - [ ] Cold-start Quickshell and inspect empty, active notification, tray/overflow, and notification-history states. Expanded UI visual inspection remains unavailable because no pointer-injection utility is installed; the local screenshot attempt showed only the collapsed pill.
