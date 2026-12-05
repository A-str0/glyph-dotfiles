# Launcher wallpaper thumbnail memory — design draft

**Status:** Draft for owner approval. No product code changes yet.

## Goal

Reduce Quickshell's retained/transient memory after repeated Mod+D `/wp` opens while preserving the existing launcher visuals, image sizes, navigation and wallpaper actions. Do not optimize by removing thumbnails or preview.

## Evidence

A controlled restart of the same dirty config was approved and performed on 2026-12-05. Old process PID 1243 (about 10 hours uptime) was stopped gracefully; fresh PID 153693 loaded `nightdrive` successfully. Quickshell build warning: Qt 6.12.0 vs installed Qt 6.12.1.

Fresh-process measurements (PSS, median of five samples; Pss_Anon in parentheses):

| State | PSS KiB | Pss_Anon KiB |
|---|---:|---:|
| Idle | 255,107 | 191,024 |
| App list open | 270,778 | 206,256 |
| `/wp` list open | 301,369 | 236,648 |
| First close after `/wp` | 284,589 | 219,916 |

Old-process PSS was 367,071–367,185 KiB; it is not a valid same-state baseline and does not establish a leak. After eight `/wp` open/close cycles (3 s per state), first-to-last closed PSS rose from 289,015 to 303,707 KiB, with intermediate fluctuation. Eight app-only cycles afterward were approximately flat: 297,523–302,092 KiB closed. Growth is almost entirely anonymous; Pss_File stayed near 64 MiB.

`/home/magesty_/.config/quickshell/nightdrive/logic/launcher.js` makes the first `/wp` row “Random wallpaper” with no thumbnail, then adds wallpaper paths as thumbnail rows. The visible rows, not the large preview, are therefore the leading candidate in the initial `/wp` sample. There are 20 wallpaper files (34.9 MiB total; maximum 3840×2160). In `/home/magesty_/.config/quickshell/nightdrive/launcher/ResultsView.qml`, thumbnail `Image`s are asynchronous, `cache: false`, and request 24×24 source size. The large preview in `/home/magesty_/.config/quickshell/nightdrive/launcher/Launcher.qml` remains separately bounded to 600×375 and is not the selected first `/wp` row.

There were 108 `qt.svg.draw: The requested buffer size is too big, ignoring` warnings in the inspected log tail. Their source is unknown; do not treat them as evidence of the wallpaper memory increase.

## Proposed minimal experiment

Change only the wallpaper result-thumbnail image cache policy in `ResultsView.qml` from `cache: false` to `cache: true`. Preserve `asynchronous: true`, the 24×24 source size, fill mode, visibility, thumbnail source, row dimensions and the full-size preview behavior. Current non-empty `row.thumb` values are produced only for wallpaper argument rows, so this targets the measured path without changing app icons or other launcher behavior.

Rationale: reuse already-downscaled thumbnail resources across launcher reopen cycles and avoid repeated decode/allocation churn. This is a hypothesis, not a guaranteed fix: Qt may retain more memory or the observed growth may be scene-graph high-water behavior unrelated to the image cache. Therefore treat the change as an A/B experiment and revert it if the acceptance conditions below are not met.

## Acceptance and validation

Compare fresh processes on the same display/configuration, with the same sampling intervals and commands, recording `PSS`, `Pss_Anon` and `Pss_File` from `/proc/<pid>/smaps_rollup`:

1. Fresh idle PSS must not increase by more than 1 MiB over the 255,107 KiB baseline.
2. App-list and first `/wp` open PSS must not increase by more than 2 MiB over their current baselines (270,778 and 301,369 KiB).
3. Across eight `/wp` open/close cycles, first-to-last closed-state PSS drift should be at most 5 MiB, versus the observed 14.35 MiB baseline drift. A material reduction (at least 8 MiB) is required to keep the change; otherwise revert and report that this candidate did not help.
4. App-only cycles must remain flat; no new warnings, QML errors, broken IPC, or visual differences in wallpaper thumbnails, preview crop, keyboard navigation, or activation.
5. Run `node --test tests/`, targeted `/usr/lib/qt6/bin/qmllint`, `git diff --check`, and a Quickshell IPC/runtime smoke. Standalone qmltestrunner cannot import the full Quickshell component because `Quickshell.Io` is unavailable there.

The PSS A/B requires another brief controlled Quickshell restart after the candidate change so that both measurements begin in equivalent fresh processes. Do not make that restart without the owner's confirmation. No other changes are in scope: no thumbnail removal, app-icon changes, preview resizing, service/polling edits, layer-shell geometry, shadow changes, `QSG_RENDER_LOOP` change, or Mod+D semantics.

## Follow-up

After the RAM design/experiment is approved and resolved, return to Mod+D QoL. The read-only scout recommends a non-actionable no-match message as the smallest safe change; keep the flat keyboard-driven interface and current slash-only command semantics unless the owner chooses otherwise.
