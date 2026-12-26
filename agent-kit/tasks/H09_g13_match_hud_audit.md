# Task H09 — G13 match HUD: integration audit after G05/G06/G12 merge (follow-up)

- **Unit:** H09 (overall-fidelity follow-up; NOT a G package, NOT part of v1.2 20-unit / F ledger; never count in task4 X/20)
- **Owner:** agent-9 (G13 owner). **Report file:** `H09_G13_MATCH_HUD_AUDIT.md` (workspace root)
- **Canonical base:** main `ccb606a` — G01–G14 merged EXCEPT G03. Your workspace Sources were refreshed to `ccb606a`; ignore any older snapshot in old reports.

## Scope (edit only these files)
`Sources/MatchUI.swift` — HUD widget build/update regions ONLY (RoundTurnCount, WB_Coin, TextBlock_Level/Round/Turn, bonus panel, hud ready log; hand/card area bindings only if HUD-owned). Do NOT edit round-end/game-over/menu-flow regions (agent-3/H03 owns those).
Read-only: `MatchCards.swift`, `MatchWorld.swift`, `Rules.swift`, `Flow.swift`, `WBView.swift`. Report exact patches for read-only files.

## Goals
1. **HUD binding audit:** on current main after G05/G06/G12 merges, trace every HUD node/text/panel from `hud ready` log through setup/turn-start/card-use/draw/round-end update; confirm G13 layout/widgets still bind and update (no renamed/missing nodes, no overwritten props, no duplicate overlays). Verify debug seeds (`DG_LEVEL`, `DG_COINS`, `DG_LIVES`, `DG_GAUGE`, `DG_DEAL`, `DG_ALC`, `DG_MATCHPHASE=cards`) still drive displayed HUD values and log state.
2. **Regression/wiring:** check G06 hooks inserted into MatchUI (`gameMenuOpenTrickList`, `trickListDismiss`, `firstHelpCtl`, `g06OwnsRuntime`) and G05 game-over ending fallback did not alter HUD overlay/z-order or leave hidden UI; verify game menu open button (`GameMenuOpenButton`) still resolves and HUD hides/restores on menu pause if evidenced.
3. **Fix** concrete HUD bugs within scope; otherwise document `no change needed` with evidence.
4. **Deliverable:** `H09_G13_MATCH_HUD_AUDIT.md`: widget matrix (`widget → node/binding → update sites → status` with `file:line`), fixes made, static checks, Mac wave-4 screenshot checklist (canonical match gameplay, cards/hand, challenge bonus, pause/menu).

## Rules / verification
- Work only in `C:\agent-kit`; never touch `.agent/queue.json`, `.agent/current-task.json`, task-progress files (`task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`); no GitHub repos/push/uploads; no secrets.
- Windows has no Swift/Xcode: static checks only; mark compile/simulator checks **PENDING MAC**.
- Minimal evidence-backed edits only. Save report early/often; finish with a concise summary.
