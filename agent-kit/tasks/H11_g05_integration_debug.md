# Task H11 — G05 endings/credits: integration audit + deterministic `DG_SCREEN=credits` hook (follow-up)

- **Unit:** H11 (overall-fidelity follow-up; NOT a G package, NOT part of v1.2 20-unit / F ledger; never count in task4 X/20)
- **Owner:** agent-11 (G05 owner). **Report file:** `H11_G05_INTEGRATION_DEBUG.md` (workspace root)
- **Canonical base:** main `ccb606a` — G01–G14 merged EXCEPT G03. Your workspace Sources were refreshed to `ccb606a`; ignore any older snapshot in old reports. NOTE: main now includes G06 (Flow `g06DebugHold`/`g06DebugScreen`, MatchUI hooks, Rules tolerant decode).

## Scope (edit only these files)
`Sources/EndingScene.swift`, `Sources/CreditsScene.swift`, `Sources/Flow.swift` — ONLY ending/credits debug switch cases in `DG_SCREEN` (e.g. `case "ending"`, new `case "credits"`) and related debug hold; `Sources/EventScene.swift` — ending/staff-roll delegation only.
Read-only: `FrontEnd.swift`, `MatchUI.swift`, `Rules.swift`, `Progression.swift`. Report exact patches for read-only files.

## Goals
1. **Debug hooks:** verify current `DG_SCREEN=ending` (presentEvent `CS_Battle_GameOver` → EventScene showEnding → EndingDirector) reaches the real ending overlay; add `case "credits": self.titleCreditsPressed()` (or direct `CreditsController.shared.presentCredits(on: stage)`) mirroring G06 debug cases, and hold controllers strongly if needed (e.g. reuse/extend debug hold without breaking G06's `g06DebugHold`). Ensure both are safe at launch from `StageVC.viewDidLoad` dispatch.
2. **Integration audit on current main:** confirm `Button_Credits → titleCreditsPressed → CreditsController.presentCredits` (G11 FrontEnd), Flow `clearStage` reset/cancel (`EndingDirector.shared.reset()`, `CreditsController.shared.cancelAll()`), EventScene `showEnding/hideEnding/showStaffRoll` delegation + `endingTapForwarded`/`resetPresentation`, MatchUI game-over ending fallback still intact after G06 edits; verify ending unlock persistence (`EndingGalleryStore`, `g.dgProgress.endings`, `progressionHasEnding/progressionUnlockedEndings`, save/load across relaunch).
3. **Fix** concrete G05 bugs within scope; mark PENDING ASSET honestly (unused `WB_Ending_Kari`, missing media).
4. **Deliverable:** `H11_G05_INTEGRATION_DEBUG.md`: wiring evidence (`file:line`), changes made, static checks, Mac wave-4 verification steps (DG_SCREEN=ending, DG_SCREEN=credits, Button_Credits click, relaunch persistence), residual gaps.

## Rules / verification
- Work only in `C:\agent-kit`; never touch `.agent/queue.json`, `.agent/current-task.json`, task-progress files (`task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`); no GitHub repos/push/uploads; no secrets.
- Windows has no Swift/Xcode: static checks only; mark compile/simulator checks **PENDING MAC**.
- Minimal evidence-backed edits only. Save report early/often; finish with a concise summary.
