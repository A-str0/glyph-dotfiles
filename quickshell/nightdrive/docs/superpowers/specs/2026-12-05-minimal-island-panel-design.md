# Minimal Expanded Island Panel — Design

## Intent
Replace the expanded island's current control-center layout with a fresh, minimal composition containing only time, CPU, RAM, the system tray, and notifications.

## Approaches
- **Rebuild the expanded panel around three simple zones (chosen):** a status row for time/CPU/RAM, a tray row, and a notifications area. This removes the unwanted UI while keeping the requested information easy to scan.
- **Keep the existing layout and hide unwanted sections:** smaller code diff, but it leaves the old panel structure and interactions in place rather than fulfilling the request to redo it completely.
- **Use separate cards for every item:** more visual separation, but adds width/height and visual weight without helping this small set of always-visible status items.

## Goals
- Expanded layout shows only a time/CPU/RAM status row, tray, and notifications.
- Notifications retain their current incoming preview/lifetime, history, default action, dismiss/clear, and keyboard behavior.
- Preserve the Night Drive theme, tray activation/menu/overflow behavior, island geometry contract, hover expansion/collapse, and existing transition timing.

## Non-goals
- Do not redesign the collapsed pill, outer island/frame, launcher, or shell-wide behavior.
- Do not remove network, Bluetooth, or MPRIS services used elsewhere (including launcher flows and the collapsed pill's playing-track fallback).
- Do not add dependencies or new controls.

## Proposed expanded layout

```text
┌────────────────────────────────────┐
│  17:42                CPU 12% RAM 61%│
├────────────────────────────────────┤
│  [system tray icons …]              │
├────────────────────────────────────┤
│  NOTIFICATIONS · 3 new     Clear all│
│  [live preview when active]          │
│  [history, opened from the heading]  │
└────────────────────────────────────┘
```

The history remains disclosure-based as today. A live notification is presented within the notifications area, not in a media row. Time is sourced from the island's existing `SystemClock`; the panel continues exposing the data-only `collapsedTrackTitle` contract required by the collapsed pill.

## Implementation boundary
Rebuild `bar/IslandPanel.qml` for the three-zone layout. Remove the expanded-only Wi-Fi/Bluetooth and media-control presentation; retain or simplify notification and tray components as needed. Keep existing shared services and the collapsed pill unchanged. Ensure the panel's `implicitWidth`/`implicitHeight` still drive `Island` and `Frame` correctly.

## Acceptance
- No expanded-panel UI for Wi-Fi, Bluetooth, media playback/progress/actions, or system-monitor launch.
- Time, CPU, RAM, tray, and notifications are visible/available in the expanded panel.
- Notification incoming/history interactions, tray actions, and collapsed-pill behavior remain intact.
- `node --test`, `git diff --check`, `niri validate`, and a Quickshell cold-start smoke check pass; visually inspect empty, notification, and tray states.
