# Nightdrive — Redesign Delta (2026-12-01)

Addendum to `2026-11-30-nightdrive-shell-design.md`. User-approved directions from the
first live-keyboard pass. New tasks T11–T15 in the implementation plan; T10 (final
review) moves after this round.

## Assets (installed 2026-12-01, outside repo)

- `~/.local/share/fonts/nightdrive/INTERDIM.TTF` — **Interdimensional** (wide techno
  display, freeware, charset 20–7e + latin-1; all-caps wide letterforms).
- `~/.local/share/fonts/nightdrive/MaterialSymbolsRounded.ttf` — **Material Symbols
  Rounded** variable font (FILL,GRAD,opsz,wght axes; Qt 6.12 `font.variableAxes`).
- `assets/MaterialSymbolsRounded.codepoints` — codepoint table committed to repo.
  Icons render as Text glyphs: `font.family: "Material Symbols Rounded"`, use
  `font.variableAxes` for `FILL: 1`, `wght: 400`.

## D1 — Corner gauges ON THE FRAME (redefined after user feedback)

The gauges are NOT floating arcs near the corners. **The frame itself is the gauge**:
the frame band (7px, inner radius 12) lights up along its own outline geometry on the
left and right sides.

- Brightness: LEFT side of the frame ring — fill runs from the top-left corner
  (starting at the top band's inner contour) down the left edge around the rounded
  corners to the bottom-left corner. Value 0 → dark, 100% → the whole left run
  (incl. both corner curves) lit `plasma`.
- Volume: RIGHT side, mirrored, `neon`.
- Unlit part of the run keeps the normal frame look (ink); optionally a faint base
  tint (`steel` @ 0.25) marks the run extent. Frame outline path = straight runs +
  quarter arcs r=12; fill length = value × run arc-length (arc-length parametrization
  must handle straight+arc segments).
- Glow pulse on value change (~600ms decay, wide low-alpha stroke along the lit
  segment). Hover % label: small zone at the LEFT/RIGHT edge midpoints (NOT corners —
  corners must stay click-through).
- Old SideScale bars removed. No click consumption anywhere except the two
  midpoint hover strips.

### D1 refinements (user feedback, 2026-12-01 01:40)

- **Stroke thinner than the band**: gauge stroke ≈ 3px centered on the frame
  centerline — the fill must NOT occupy the full 7px band width; frame ink stays
  visible on both sides of the lit line.
- **Run shape 3:2 (top : side)**: the run is an L hugging the corner — top segment
  length T and side segment length S with T : S = 3 : 2 (corner arc excluded from
  the ratio; concrete: S = 0.2 × screen height, T = 1.5 × S). Fill starts at the
  far end of the top segment (the point nearer screen center) and travels toward
  the corner, then down the side to the end of S at 100%. Mirrored for the right
  run.


## D2 — Inner corners: island melts into the frame

The top frame band and the island read as ONE silhouette: where the island's sides
meet the band, two concave fillet arcs (r ≈ 10px) connect band inner edge → island
outline on each side. No visual gap between island and band.

- Frame needs the island's dynamic width: bind via property (island reports width,
  shell wires it into Frame). Frame Shape path draws fillets around centered cutout
  of `islandWidth` (+ small padding).
- Island stays a separate PanelWindow (masking unchanged).

## D3 — Collapsed island content

Layout symmetric around a **dead-centered clock**:

- Left slot (battery-sized): **RAM indicator** — `memory` icon + percent
  (same font/size as battery slot on the right).
- Right slot: **battery** — `bolt` icon (charging, `grass`) or `battery_full`
  icon + percent text; color rules unchanged (charging grass, <20% blood).
- Numerals and clock use **Interdimensional** (Theme.displayFont), body text stays
  default. Island height target ≤ 34px (reduce padding; wide-low font reads small).

## D4 — Expanded island v2 (single card, ~380px, springy)

Stacked sections in one card:

1. **Quick toggles row**: wifi, bluetooth (reuse Net/Bt services; icon + label +
   state color; click toggles, right-click/long-press could open details later).
2. **System widget**: CPU / RAM / Storage mini-bars. Storage = root fs usage via
   `df` poll (5s, Process). Click → launches **gnome-system-monitor** (DesktopEntry).
3. **Mini-player**: compact — cover/no-cover icon, title·artist marquee if needed,
   play/pause, prev/next (reuse Mpris services from T4).
4. **Notifications** (existing Notifs history list from T5) — kept below.

## D5 — Launcher & `/` commands v2

- **Flat command list**: `/` shows ALL leaf commands in ONE fuzzy-filtered list,
  each row = Material icon + label (+ hint text right). No submenu navigation,
  no breadcrumbs, no up-level. Wifi/bt remain the only dynamic entries: their rows
  ("Connect Wi-Fi…", "Bluetooth devices…") switch the view to the network/device
  list (the second view mode stays, entered directly).
- **MRU sorting**: launcher apps sorted by recently-used count; persisted via
  FileView at `~/.local/state/nightdrive/launcher-mru.json` (XDG_STATE_HOME).
- **Look**: rows 40px, icon 22px `FILL 1`, app icons via image://icon/, hover
  glow + accent underline on selection, springy open/close (scale 0.96→1.0 +
  fade, SpringAnimation), background blur-free (keep solid panel color).

## D6 — Fluidity pass (whole shell)

- All `Behavior on` numeric animations → `SpringAnimation` (spring ≈ 3–4,
  damping ≈ 0.9–1.0, mass ≈ 1.1; epsilon small enough to settle).
- Hover micro-interactions: island sections, launcher rows, toggles (scale 1.02
  or brightness lift), press feedback (scale 0.98).
- Island expand/collapse: springy width/height morph; notification pill slides.

## Non-goals this round

No accent-from-cover theming, no CRT texture, no multi-monitor redesign.
T10 parked minors list keeps accumulating; final review sweeps it after T11–T15.
