# Mod+D: feedback and selected-row QoL

Date: 2026-12-05. Status: proposed from the user's request in m02099; no launcher code changed yet.

## Intent

Make Mod+D's keyboard behavior match what is visibly highlighted, make empty results understandable, and expose the existing slash-only command mode without changing its grammar or adding UI clutter.

## Findings

- `launcher/Launcher.qml` routes Enter through `RegistryHost.rows[results.currentIndex]`, while `completeFirst()` scans `RegistryHost.rows` from index 0. The Tab behavior is therefore confirmed to ignore the highlighted row. The Enter path appears index-based in source; because the user reports it also chooses the first row, route activation through the actual current delegate and add regression coverage rather than assuming the report is explained.
- A non-empty query with no matches produces zero rows and a zero-height `ListView`; no feedback is rendered. The input placeholder currently hints at `/`, and typing `/` lists the commands, but the hint can be clearer and no-match can direct users there.
- In argument mode, the first argument row is visually current, but Enter is intentionally a no-op until arrow/click sets `explicitPick`. Preserve this execution safeguard, but explain it next to the list.

## Approved scope requested

1. Enter and Tab use the actually highlighted delegate's row. Tab completes only that row; if it is absent or a status placeholder (`:__scan__`, `:__empty__`), Tab does nothing rather than silently choosing another row. Preserve existing completion formats and the explicit-pick safeguard for running argument rows.
2. Show a compact no-results message for a non-blank query with zero rows, suggesting `/` to browse commands. Clarify the blank-field placeholder as “/ — список команд”.
3. When an actionable argument row is only auto-highlighted and has not been explicitly chosen, show “↓ выберите вариант, затем Enter”. Do not remove the guard that prevents accidental execution.

## Non-goals

- Do not change command parsing, slash-only syntax, registry contents, execution/MRU policy, key bindings, or launcher geometry/theme beyond fitting the helper line.
- Do not add tiles, new dependencies, or alter argument scan/status-row behavior.
- Preserve all unrelated dirty changes in the existing checkout; no staging or commits.

## Acceptance

- A non-first highlighted row is the row used by both Enter and Tab.
- Tab on a status row or with no current delegate is a no-op; it never falls back to row zero.
- No-match feedback is visible only for non-blank queries with zero rows; blank input retains app MRU and the command hint.
- The argument hint appears only until explicit arrow/click selection; Enter on an auto-highlighted argument remains a no-op, while explicitly selecting then pressing Enter still activates it.
- Run Node tests, targeted `qmllint`, `git diff --check`, and reload Quickshell. Full launcher QML cannot currently be loaded by standalone qmltestrunner because `Quickshell.Io`'s plugin is unavailable; verify these interactions in the running shell if safe, otherwise report the limitation.
