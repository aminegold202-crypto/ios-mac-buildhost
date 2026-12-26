# Task F12 — WB_GameMenu button/pause wiring audit (post-20 follow-up, audit only)

- **Unit:** F12 (post-20 follow-up; does NOT change the task4 20-unit ledger and is never counted in X/20)
- **Agent role:** agent-4
- **Report file:** `F12_GAMEMENU_WIRING_AUDIT.md` (workspace root)
- **Workspace:** `C:\agent-kit` (Windows RDP)
- **Ownership:** You own `F12` only. Audit/read-only: make **no source or resource edits**. Do not edit any `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, queue/current-task files. Do not assign/queue tasks. Do not touch settings (U16 parked; match/menu focus only).

## Goal
Audit the U14 game menu / `WB_GameMenu` pause overlay wiring in current `main` against the real WBA assets and match flow, so any remaining button/logic gaps are explicit for U14 acceptance/U17 pause verification.

## Method
1. Use current `main` via the public repo tarball/API or workspace `Sources/` (record commit SHA and whether workspace was stale; current main includes U14 source `e8bbe84` + later).
2. Inspect `Sources/MatchUI.swift` `gameMenu*` functions, `WB_GameMenu`/menu node wiring in `WBView.swift`, and related `Resources/wb/*GameMenu*` / text keys where present. Cross-check against F01/F04 reports if useful (read-only).
3. For each menu control (open/MENU, Resume/Back, Settings, Title, Quit, any Close/outside tap) record: exact `file:line`, close/open/pause state behavior, callback/log hook, and whether it opens the real `WB_GameMenu` overlay vs closes/stand-ins. Verify localization key existence for menu labels via `Resources/text` if available.
4. Check pause semantics: does opening pause stop/pause timers/motion/logic as expected, and does closing resume cleanly? Report only code-provable behavior; label runtime/simulator behavior **PENDING MAC**.
5. Note unused/missing WB menu assets or placeholders with exact evidence; no speculation.

## Constraints / honesty
- Windows only: no Xcode/swiftc/simulator/device. Do not fabricate runtime screenshots/logs; mark runtime checks **PENDING MAC**.
- No source edits.

## Deliverable
`F12_GAMEMENU_WIRING_AUDIT.md`: checked SHA, method, control-by-control table, pause/resume trace, localization/asset check results, top remaining U14/pause gaps with `file:line`.
