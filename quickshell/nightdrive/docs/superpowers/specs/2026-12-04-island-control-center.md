# Island Control Center — design proposal

**Status:** owner-approved (m03489). Implementation is underway against this proposal.

## Goal
Make the island understandable at a glance and genuinely interactive, while preserving its dark Night Drive visual language, compact collapsed pill, notification behavior, and existing tray.

## Collapsed state
- Keep the clock geometrically centered.
- Remove the battery percentage from the island; the mirrored frame gauge remains the only charge display.
- Use equal left/right slots to preserve balance: left = labeled `RAM 62%`; right = notification bell/count when notifications exist, otherwise a music-note icon and the current track title while an MPRIS player is playing. If neither exists, leave the right side visually empty. Do not show Wi-Fi as collapsed-state filler.
- Cap/elide the collapsed track title at 140 px; keep slot widths symmetric so the centered clock never shifts or the pill grows without bound.
- Example: `RAM 63%   17:04   ♫ Track…`; notifications retain priority over the track.

## Expanded state: two-row control center
Conceptual wireframe (exact dimensions to follow current theme and screen constraints):

```text
┌──────────────────────────────────────────────────────────────────┐
│  SYSTEM                         CONNECTIONS                       │
│  CPU  12%  ▂▃▂     RAM 62%      Wi-Fi  HomeNet  · 72%   Bluetooth │
│  [Open System Monitor]           [connected device or “off”]       │
├──────────────────────────────────────────────────────────────────┤
│  ♪  Track — Artist                      42%   [previous][pause][next]│
│     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
├──────────────────────────────────────────────────────────────────┤
│  Tray icons…                    Notifications  3     [Clear…]      │
└──────────────────────────────────────────────────────────────────┘
```
- Replace unlabeled inline symbols with named groups and clear section headings. Network shows the actual connected SSID, signal quality, and explicit Bluetooth/device status; connection groups remain clickable to open their existing `/wifi` and `/bt` flows.
- System group presents CPU and memory with explicit labels and an explicit `Open System Monitor` action. Its executable/desktop entry must be resolved from installed applications, not hard-coded until confirmed.
- Media card is separated from other status. Left click toggles play/pause; right click skips to next; wheel adjusts that player's MPRIS volume only when `volumeSupported && canControl`, clamped to [0,1]. Show unavailable controls as disabled, with small visible hints so actions are discoverable. Do not change system volume or seek on wheel.
- Preserve notification history and tray access. Replace unexplained red dot / icon-only clear action with a labeled notification count and labeled clear action; provide a visible focus/hover affordance and retain keyboard access.
- Keep existing notification-expanded state coherent with this layout; no auto-rotating pages.

## Guardrails and acceptance
- Preserve existing island hover/collapse timing, notification lifetime/hover pause/default action, Wi-Fi password flow, tray behavior, custom colors/fonts, and frame geometry.
- Keep central clock fixed in collapsed mode; no battery percentage duplication.
- `node --test` passes; `niri validate` unaffected; live smoke checks for mouse/scroll, keyboard focus, notification incoming/dismiss/history, network navigation, tray, player capability guards, and opening System Monitor.
- Screen size is 1920×1200; avoid making the panel needlessly taller/wider than its content. Keep legible contrast and 44px-equivalent hit targets where practical for pointer precision; use explicit hover/focus feedback.

## UI guidance applied
Prefer explicit labels over color/icon-only meaning, keep interactive controls focus-visible, and avoid auto-rotating or hidden-only navigation. Existing MPRIS APIs are the source of capabilities; only offer commands the active player reports.
