# Glyph Island and Charge Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make Mod+D unfold from the island and make battery level readable at a glance.

**Architecture:** Keep separate launcher and frame surfaces; coordinate their presentation per screen without moving search logic. Replace only the battery track rendering and preserve power behavior.

**Tech Stack:** Quickshell, Qt Quick/QML, Niri, Node test runner.

**Spec:** `docs/superpowers/specs/2026-12-06-glyph-island-and-charge-design.md`

## Global Constraints

No new dependencies. No greeter, startup animation, OSD relocation or RAM optimization in this slice. Do not deploy to the live config automatically.

## Review Focus

- Mod+D on a second monitor: only its island transforms; other monitors remain unchanged.
- Immediate typing and Escape during animation: no delayed input or stuck state.
- Opening with a prefill and selecting a result: same behavior as before.
- Charge track stays visible and hoverable on the frame when the launcher opens outside its bounds.
- No battery or a narrow frame: no dangling hit area or negative width.

### Task 1: Mod+D island

**Files:** `quickshell/glyph/shell.qml`, `quickshell/glyph/bar/Frame.qml`, `quickshell/glyph/bar/Island.qml`, `quickshell/glyph/launcher/Launcher.qml`.

- [ ] Record baseline for two screens, immediate typing, Escape while opening, and prefilled command launch. Confirm the current visual mismatch (separate menu rather than replacement).
- [ ] Use the screen actually displaying `Launcher` as the source of truth for which island hides its ordinary contents; pass that state into the frame. Use the corresponding island geometry for placing the launcher search header and revealing results downwards. Keep keyboard focus acquisition independent of animation; preserve existing opening, prefill and closing paths. Do not change `PowerGlyph.qml`.
- [ ] Recheck the baseline in Niri and assert the search occupies the island header, results attach beneath it, and only the active island transforms. Confirm immediate Escape restores normal contents and the battery track remains visible. If visual verification is unavailable, report it rather than marking it passed.
- [ ] Commit the launcher task independently.

### Task 2: Battery track

**Files:** `quickshell/glyph/bar/PowerGlyph.qml`; consult `quickshell/glyph/bar/Frame.qml` for hit-region bindings without editing it unless integration requires it.

- [ ] Capture baseline geometry at 0%, 50% and 100% (use a fixture or a test-only charge override, not production system settings). Confirm the old rendering duplicates the level around the center.
- [ ] Replace the repeated mirrors with a centered single track: fixed nominal width capped to available space, faint full-length background, fill from the left with `fill.width = track.width * root.charge`. Align the existing hover hit area to the track. Preserve low-battery tint, plugged-in pulse, existing hover details and unavailable handling.
- [ ] Verify fill widths equal 0, half and full track width respectively; verify no negative width at narrow sizes, no interaction without a battery, exact percentage on hover, and low-charge tint/plug-in pulse. Report any checks not performed on hardware.
- [ ] Commit the battery task independently.

### Integration

- [ ] Review both changes and run `node --test quickshell/glyph/tests/*.test.js` from the repository root. Check both features together in Niri, including switching monitors and reaching the battery tooltip after closing Mod+D. Report any gaps before deployment.
