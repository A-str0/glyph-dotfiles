# Launcher Wallpaper Thumbnail Memory Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Reduce retained memory across repeated `/wp` launcher opens without changing wallpaper thumbnails, preview, controls, or appearance.

**Architecture:** Run one controlled `cache: false`→`cache: true` experiment on the existing wallpaper-result thumbnail `Image` in `ResultsView.qml`. Retain the one-property change only if equivalent fresh-process PSS measurements meet the approved thresholds; otherwise revert and report that this cache candidate did not help.

**Tech Stack:** Quickshell 0.3.2, QML/Qt Quick `Image`, shell IPC, Linux `/proc/<pid>/smaps_rollup`, Node.js tests, `qmllint`.

**Spec:** `docs/superpowers/specs/2026-12-05-launcher-wallpaper-thumbnail-memory.md`

## Global Constraints

- Preserve the 24×24 wallpaper thumbnail source size, `asynchronous: true`, fill mode, row geometry, sources, and visible output.
- Do not change the large preview image in `launcher/Launcher.qml:399`, app icons, launcher selection/keyboard/IPC, wallpaper actions, or Mod+D semantics.
- Use fresh Quickshell processes on the same display/configuration for the A/B; record PSS, Pss_Anon, and Pss_File, not RSS alone.
- Keep `cache: true` only if idle PSS increases by no more than 1 MiB, app/first-`/wp` open PSS by no more than 2 MiB, and eight-cycle closed-state drift is at most 5 MiB with at least 8 MiB improvement over the 14.35 MiB baseline drift; otherwise restore `cache: false`.
- The owner approved one additional brief restart for this A/B. Do not restart Quickshell for unrelated work.
- Preserve all unrelated pre-existing dirty changes; do not stage, commit, or reset the mixed workspace.

## Review Focus

- Empty thumbnail source: the `Image` stays hidden and never loads `file://`; existing `launcher.test.js` fixture pins `thumb: ""` for the random row.
- Wallpaper thumbnail size: only non-empty wallpaper `thumb` paths are cached; `sourceSize` remains exactly 24×24.
- Large preview isolation: `Launcher.qml:399` remains `cache: false`, source size and crop remain unchanged.
- Memory regression: fresh idle and first-open PSS remain within the approved 1 MiB/2 MiB tolerances.
- Repeated-open retention: eight `/wp` cycles meet the ≤5 MiB drift and ≥8 MiB improvement gates, while app-only cycles remain flat.

---

### Task 1: A/B the wallpaper-result thumbnail cache policy

**Working directory:** `/home/magesty_/.config/quickshell/nightdrive`

**Files:**
- Modify: `launcher/ResultsView.qml:44` (wallpaper-row thumbnail `Image` only)
- Update: `docs/superpowers/plans/2026-12-04-memory.md` with the result after the A/B; do not change the historical baseline before measuring.
- Test: live Quickshell PSS profile described below; existing `tests/launcher.test.js` remains the data/row-shape check.

**Interfaces:**
- Consumes: `ResultsView`'s existing `required property var row`; `row.thumb` is non-empty only for wallpaper rows (`logic/launcher.js:218`). The thumbnail item already has `sourceSize.width: 24`, `sourceSize.height: 24`, and `asynchronous: true`.
- Produces: same row image and appearance, with only the thumbnail image-cache policy changed. Do not modify `Launcher.qml`'s large preview image (`cache: false`).

- [x] **Step 1: Record the pre-change performance test (RED)**

  This is a real runtime PSS acceptance test, not a source-text test. Use the approved baseline from fresh PID 153693. Five samples 2 s apart gave idle median 255,107 KiB PSS; app-list median 270,778 KiB; `/wp` median 301,369 KiB; first close median 284,589 KiB. Eight `/wp` cycles (3 s open, 3 s closed) drifted from 289,015 to 303,707 KiB closed (14.35 MiB), failing the approved ≤5 MiB threshold by 9.35 MiB. Eight app-only cycles were flat at 297,523–302,092 KiB closed. Record matching Pss_Anon and Pss_File from `smaps_rollup` during the post-change run.

- [x] **Step 2: Change only the thumbnail image cache setting**

  Temporarily changed the wallpaper thumbnail `Image`'s `cache: false` to `cache: true`, keeping `visible`, `source`, 24×24 `sourceSize`, `fillMode`, and `asynchronous` unchanged. Restored `cache: false` after the idle regression gate failed; final source behavior matches baseline.

- [x] **Step 3: Run code-level and configuration checks**

  Run:

  ```bash
  node --test tests/
  /usr/lib/qt6/bin/qmllint -I /usr/lib/qt6/qml -I . launcher/ResultsView.qml
  git diff --check
  niri validate
  ```

  Expected: Node tests pass; targeted `qmllint` exits 0 with no output (current baseline); diff check clean; `niri validate` prints `config is valid`. Standalone qmltestrunner cannot load the full Quickshell component because `module "Quickshell.Io" plugin "quickshell-ioplugin" not found`.

- [x] **Step 4: Restart once and run the fresh-process A/B**

  Use the previously approved brief restart after the one-property edit. For each steady state, collect five samples 2 s apart from `/proc/<pid>/smaps_rollup`, recording `Pss`, `Pss_Anon`, and `Pss_File`:

  Identify the new `qs` PID from `ps -C qs -o pid,args`. For each steady state, run this five-sample collector with that PID, waiting 2 s between samples:

  ```bash
  for i in 1 2 3 4 5; do
    awk '/^(Pss|Pss_Anon|Pss_File):/ { print $1, $2, $3 }' "/proc/$PID/smaps_rollup"
    sleep 2
  done
  ```

  Measure fresh idle after settling; open the app list with `qs -c nightdrive ipc call launcher toggle` and measure; open `/wp` with `qs -c nightdrive ipc call launcher open /wp` and measure; close with `qs -c nightdrive ipc call launcher toggle` and measure. Then run eight `/wp` open/close cycles, waiting 3 s in each state and recording the closed sample each time; run eight app-only open/close cycles as the control. Use the same `qs` IPC calls for every cycle.

  Post-change waits were recorded in the progress ledger; the prior baseline recorded 5 samples 2 s apart and 3 s/cycle, but did not preserve per-state settle durations, so equivalent steady-state timing cannot be confirmed. PSS was nonstationary even with the launcher closed (it moved by ~15 MiB without launcher action), so the idle absolute comparison is not causal; preserve this caveat. Do not use the pre-restart process as the post-change sample.

- [x] **Step 5: Keep the experiment only if all PSS gates pass**

  Decision: restored `cache: false` because measured idle medians were above the +1 MiB gate: first 263,135 KiB (+8,028) and after cycles 263,837 KiB (+8,730) vs. 255,107 baseline. The app median after 5s was 272,968 KiB (+2,190, 142 KiB over the +2 MiB gate), then fell to 263,229 after an additional 20s; `/wp` similarly fell from 285,474 after 5s to 281,674 after +20s. The later app/`/wp` states and repeated-cycle drift looked lower, but the idle gate failed and state-settle timing was not equivalent; PSS also varied substantially. No causal RAM win is claimed. `qs log` had no QML `ERROR`; 24×24 source size, async, crop, and preview were unchanged. Final `git diff --check` is recorded below.

- [x] **Step 6: Record the outcome**

  Updated `docs/superpowers/plans/2026-12-04-memory.md`, this plan, and `.superpowers/sdd/2026-12-05-launcher-wallpaper-thumbnail-memory/progress.md` with the cache-on PSS profile, nonstationarity/settle-time caveat, failed idle gate, and revert decision. PSS collector logs are in that SDD workspace. Final checks after revert: `node --test tests/` 246/246; targeted qmllint exit 0/no output; `niri validate` → `config is valid`; `git diff --check` clean; `git diff -- launcher/ResultsView.qml` empty. Running PID 198586 log reloaded `Configuration Loaded` and has no QML `ERROR` (one unrelated portal registration warning remains). No physical mouse interaction was changed or separately tested; the final source matches its pre-experiment state. Focused GPT-6 Luna Max review found one P2 stale ledger bullet; fixed, with no other actionable findings. Because BASE=HEAD, no commit-range review package was possible; the focused artifact review was used. Keep the ignored SDD workspace/raw measurements for audit; no files were staged or committed.
