# Task H04 — G06 meta screens & save: static compile-hardening + save round-trip audit (follow-up)

- **Unit:** H04 (overall-fidelity follow-up; NOT a G package, NOT part of v1.2 20-unit / F ledger; never count in task4 X/20)
- **Owner:** agent-4 (G06 owner). **Report file:** `H04_G06_STATIC_COMPILE_AUDIT.md` (workspace root)
- **Canonical base:** main `ccb606a` — G01–G14 merged EXCEPT G03 (G03 agent-13 owns search files). Your workspace Sources were refreshed to `ccb606a`; ignore any older snapshot in old reports.

## Scope (edit only these files)
G06 files: `ChoiceUI.swift`, `DialogueUI.swift`, `HelpUI.swift`, `ItemRewardUI.swift`, `RewardAcceptUI.swift`, `SearchHudUI.swift`, `SoulResultUI.swift`, `TipsUI.swift`, `ToastUI.swift`, `TrickListUI.swift`, `SaveSystem.swift`.
Read-only: `WBView.swift`, `WB.swift`, `Core.swift`, `Rules.swift`, `MatchUI.swift`, `Flow.swift`. If a fix belongs in a read-only file (e.g., `DGProgressData` decode in `Rules.swift` — agent-8/H08 owns), report the exact patch (`file:line` + diff) instead of applying.

## Goals
1. **Static compile-hardening of the 11 G06 files:** check every construct against the real API in `WBView.swift`/`WB.swift`/`Core.swift`/`Rules.swift`: `WBTreeView.age` type (`CFTimeInterval`) vs `CGFloat` casts, optional closures (`tree.play/stop/animDef`), `Res.shared.dataJSON`/`image` return types (`Any?` casts), `JObj` literal heterogeneous typing, `WBNode(name:cls:props:slot:)`, overloads/visibility (`fileprivate`/`private`/top-level helpers), `for (i, g0)` binding patterns, implicit self, optional chaining. Fix every likely `swiftc` parse/typecheck error or warning while keeping behavior identical. Note: Mac wave 3 is compiling `ccb606a` right now; your fixes will go into wave 4 — be conservative and precise.
2. **Save/continue round-trip:** review `SaveSystem.swift` + G06 additions read-only in `Rules.swift` (`DGProgressData` tolerant `init(from:)`, `save_run`/`load_run`, `g06NotifySaveRun`, `g06LogResume`). Verify every stored property including G12/G05 fields is decoded with correct defaults and re-encoded; note any missing field or asymmetry with exact patch for H08.
3. **Debug screen readiness:** confirm every G06 `DG_SCREEN` case (`tricklist`, `soultrickresult`, `soulresult`, `soultrickhelp`, `tips`, `tutorial`, `itemget`, `keyitem`, `choicesimple`, `searchhud`, `banner`, `blackbelt`, `deathcall`, `toast`, `titleconfirm`, `challenge`, `rewardaccept`) resolves to existing controllers/symbols with no compile blockers; list per-screen Mac check steps.
4. **Deliverable:** `H04_G06_STATIC_COMPILE_AUDIT.md`: per-file issue/fix table (`file:line`), API evidence citations, static checks, save round-trip field table, PENDING MAC compile/debug-screen checklist.

## Rules / verification
- Work only in `C:\agent-kit`; never touch `.agent/queue.json`, `.agent/current-task.json`, task-progress files (`task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`); no GitHub repos/push/uploads; no secrets.
- Windows has no Swift/Xcode: static checks only (Python delimiter/identifier/type scans); mark compile/simulator **PENDING MAC**.
- Minimal evidence-backed edits only. Save report early/often; finish with a concise summary.
