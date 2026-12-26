# Task H08 — G12 progression: save persistence + mechanics audit after G06 (follow-up)

- **Unit:** H08 (overall-fidelity follow-up; NOT a G package, NOT part of v1.2 20-unit / F ledger; never count in task4 X/20)
- **Owner:** agent-8 (G12 owner). **Report file:** `H08_G12_PROGRESSION_SAVE_AUDIT.md` (workspace root)
- **Canonical base:** main `ccb606a` — G01–G14 merged EXCEPT G03. Your workspace Sources were refreshed to `ccb606a`; ignore any older snapshot in old reports.

## Scope (edit only these files)
`Sources/Rules.swift` (progression/save/load/restore functions only), `Sources/Progression.swift`.
Read-only: `SaveSystem.swift`, G06/G05 UI files, `Flow.swift`, `MatchUI.swift`. Report exact patches for read-only files.

## Goals
1. **Save persistence audit:** inspect `DGProgressData` (stored properties + G06 custom `init(from:)`) and verify every field (incl. G12/G05/G06: `bStarted`, `difficulty`, `level`, `totalXP`, `coins`, `gameLevel`, `round`, `challengeUnlocked`, `challengeSeen`, `seenRanks`, `firstHelp`, `tips`, `readTips`, `souls`, `endings`, `run`, `runChallenge`, and any others) is decoded with correct default and encoded symmetrically (synthesized `encode(to:)` still emitted with custom `init(from:)` — confirm no field omitted). Verify `GameState` snapshot encode/decode path in `save_run`/`load_run`/`sync_progress`; document behavior if a run snapshot fails decode.
2. **G12 mechanics preservation:** verify difficulty selection, alcohol/level bands, XP/level curves, coins/lives, challenge unlock/start/continue/new-game, rewards/growth, cross-match carry-over (`restore_state`, `progress_save/load`, `EndingGalleryStore` fields) remain intact after G05/G06/G11 edits; fix concrete defects in scope with `file:line` evidence.
3. **Deliverable:** `H08_G12_PROGRESSION_SAVE_AUDIT.md`: field table (property, decode default, encode present, notes), defects fixed (`file:line` + why), static checks, Mac wave-4 persistence/E2E checklist (challenge start, save→relaunch→continue at .match and .search stand-in, endings persistence).

## Rules / verification
- Work only in `C:\agent-kit`; never touch `.agent/queue.json`, `.agent/current-task.json`, task-progress files (`task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`); no GitHub repos/push/uploads; no secrets.
- Windows has no Swift/Xcode: static checks only; mark compile/simulator checks **PENDING MAC**.
- Minimal evidence-backed edits only. Save report early/often; finish with a concise summary.
