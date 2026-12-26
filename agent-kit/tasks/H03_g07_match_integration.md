# Task H03 — G07 match: integration regression audit after G05/G06/G12 merge (follow-up)

- **Unit:** H03 (overall-fidelity follow-up; NOT a G package, NOT part of v1.2 20-unit / F ledger; never count in task4 X/20)
- **Owner:** agent-3 (G07 owner). **Report file:** `H03_G07_MATCH_INTEGRATION.md` (workspace root)
- **Canonical base:** main `ccb606a` — G01–G14 merged EXCEPT G03. Your workspace Sources were refreshed to `ccb606a`; ignore any older snapshot in old reports.

## Scope (edit only these files)
`Sources/MatchUI.swift` — match round/end/game-over/menu-flow regions ONLY (do NOT edit HUD widget binding regions owned by agent-9/H09); `Sources/MatchCards.swift`, `Sources/MatchWorld.swift`, `Sources/MatchFlowUI.swift`.
Read-only: `Rules.swift`, `Flow.swift`, `FrontEnd.swift`, `EndingScene.swift`, G06 files. If a bug is in read-only files, report the exact patch (`file:line` + diff) instead of applying.

## Goals
1. **Round-end / game-over routes:** statically trace win / lose / draw / challenge game-over after G05 (`EndingDirector.presentGameOverEnding` fallback), G06 (`save_run` hooks, `g06OwnsRuntime` autosave toast, GameMenu TrickList/first-help) and G12 progression edits. Verify exactly-once callbacks, `level_won`/`search_begin`/`where_=1`/`save_run` ordering, ending→growth→next/retry/title, no double-dismiss/cancel.
2. **GameMenu / TrickList / Help wiring:** verify G06 hooks (`gameMenuOpenTrickList`, `trickListDismiss`, first-help `HELP_000`) and autosave ownership still integrate with existing GameMenu/Discard/PickGlass flow; check `WB_GameMenu` pause overlay open/close returns to same match state.
3. **G07 flow preservation:** confirm hand open/deal/tap/use-card, `MatchFilmController` (`MP_MainGame_RunSkill` stand-in), pick-glass allow + cancel/non-cancel, discard confirm/need label, draw still wired (`file:line`). Fix concrete regressions only within scope.
4. **Deliverable:** `H03_G07_MATCH_INTEGRATION.md` with: findings table (`file:line`, status PASS/FAIL/PARTIAL/PENDING MAC/PENDING ASSET), fixes made, static checks, Mac wave-4 regression checklist + shots.

## Rules / verification
- Work only in `C:\agent-kit`; never touch `.agent/queue.json`, `.agent/current-task.json`, task-progress files (`task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`); no GitHub repos/push/uploads; no secrets.
- Windows has no Swift/Xcode: static checks only; mark compile/simulator checks **PENDING MAC**.
- Minimal evidence-backed edits only; no invented behavior/assets. Save report early/often; finish with a concise summary.
