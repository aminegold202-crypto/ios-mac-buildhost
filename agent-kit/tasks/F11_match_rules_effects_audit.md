# Task F11 — Match rules / special-effect coverage audit (post-20 follow-up, audit only)

- **Unit:** F11 (post-20 follow-up; does NOT change the task4 20-unit ledger and is never counted in X/20)
- **Agent role:** agent-2
- **Report file:** `F11_MATCH_RULES_EFFECTS_AUDIT.md` (workspace root)
- **Workspace:** `C:\agent-kit` (Windows RDP)
- **Ownership:** You own `F11` only. Audit/read-only: make **no source or resource edits**. Do not edit any `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, queue/current-task files. Do not assign/queue tasks. Do not touch settings (U16 parked; match focus only).

## Goal
Produce a verified implementation matrix for the match (U17) special-card effects and core rules flow in current source, so remaining match verification gaps are explicit.

## Method
1. Use the latest public repo `main` tarball/API or the workspace `Sources/` (note the commit/main SHA checked; if workspace is stale, fetch current main like F05 and say so).
2. Inspect `Sources/Rules.swift`, `Sources/Match*.swift`, `Sources/Widgets.swift`, `Sources/Flow.swift` (match entry) for every trick card / special effect used by the match: CHECK, COOLOFF, BLESSING, BELL, BREAK, DOPING, HEAVENHELL, PUKEYKISS, RESET, TWOHAND (and any others found in the card data/rules tables).
3. For each effect record: exact `file:line`, whether implemented (state/appearance/duration/logic) vs stub/fallback/log-only; which phase it applies (hand/card pick/round end), the observable expected behavior/log hook, and residual risk for U17 Mac E2E.
4. Also trace the core match flow: deal/hand, bottle/glass pick, drink pick, round end/results/growth, win/lose/game-over, and U14 pause overlay hook; list concrete gaps with `file:line` only where code evidence exists.
5. Verify JSON/data/card IDs you cite exist (e.g. grep in `Resources/` where present); do not speculate without citing code/data.

## Constraints / honesty
- Windows only: no Xcode/swiftc/simulator/device. Mark all runtime/Mac verification **PENDING MAC**. Do not claim any effect works at runtime unless source/rules evidence is explicit, and label it "source trace, runtime PENDING MAC".
- No fabricated results, no source edits.

## Deliverable
`F11_MATCH_RULES_EFFECTS_AUDIT.md`: checked SHA, method, effect matrix table, core-flow gap table, counts (implemented / partial / stub / not found), and top match-focused follow-ups.
