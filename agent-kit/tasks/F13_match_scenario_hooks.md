# Task F13 — U17 match scenario debug-hook matrix (post-20 follow-up, audit only)

- **Unit:** F13 (post-20 follow-up; does NOT change the task4 20-unit ledger and is never counted in X/20)
- **Agent role:** agent-1
- **Report file:** `F13_MATCH_SCENARIO_HOOKS.md` (workspace root)
- **Workspace:** `C:\agent-kit` (Windows RDP)
- **Ownership:** You own `F13` only. Audit/read-only: make **no source or resource edits**. Do not edit task/progress files (`task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`) or queue/current-task files. Do not assign/queue tasks. Match-only; settings parked.

## Goal
Give the Mac runner an exact, code-verified launch/scenario matrix for the remaining U17 match E2E gaps by checking which debug hooks and log lines actually exist in current main (`3a30e74`, includes U14 game menu/F01/F03/F04/F06).

## Required scenarios to trace
1. Post-fix remote `/touch` card taps + hand/card interactions (`DGControlServer`, `StageVC.dgRemoteTouch`, `DGRemoteTouchable` conformances).
2. FamRule scenario: suggestion panel, guide/tutorial modals (F01), View Hand/help page, change accepted/refused loop, `DG_MATCHPHASE=famRule`, `DG_FAM`, `DG_DEAL`.
3. Round-end / growth / result / win-lose: `DG_RESULT`, `DG_LIVES`, `DG_XP`, `DG_OK`, `DG_CHOICE` and related env hooks/log lines.
4. Card effects: `DG_MATCHPHASE=cards`, `DG_DEAL` card selection, each card type/effect path (CHECK/COOLOFF/BLESSING/BELL/BREAK/DOPING/HEAVENHELL/PUKEYKISS/RESET/TWOHAND).
5. Match pause / U14 game menu: `gameMenuOpen`, Setting/Title/Quit/Resume/Back buttons, `menuPaused`, debug hook env if any.

## Method / deliverable
- For every env var/flag referenced in the task/report, grep current `Sources/*.swift` and record exact `file:line`, whether it is consumed, what values it accepts, and the exact `dgLog(...)` lines expected.
- Clearly list **missing hooks** (mentioned in old U17 report but not present or renamed in current main) and **existing hooks** usable now.
- Windows static only; mark all runtime/simulator results **PENDING MAC**. Do not speculate beyond code.

`F13_MATCH_SCENARIO_HOOKS.md`: checked SHA, hook table per scenario, exact ready-to-run env examples for Mac, missing/stale hook list.
