# Task H12 — G08 flow transitions / overlay lifecycle audit after G04/G05/G06 merges (follow-up)

- **Unit:** H12 (overall-fidelity follow-up; NOT a G package, NOT part of v1.2 20-unit / F ledger; never count in task4 X/20)
- **Owner:** agent-12 (G08 owner). **Report file:** `H12_G08_FLOW_LIFECYCLE.md` (workspace root)
- **Canonical base:** main `ccb606a` — G01–G14 merged EXCEPT G03. Your workspace Sources were refreshed to `ccb606a`; ignore any older snapshot in old reports.

## Scope (edit only these files)
`Sources/Flow.swift` — ONLY `clearStage()` and screen transition/show helpers (`showIntro`, `showWalkOpening`, `showBarScene`, `showGlassCheersScene`, `startIntro`, `presentEvent`, `startMatch` teardown) — do NOT edit `dgRemoteTouch` (H10), `DG_SCREEN` ending/credits cases (H11), or search/match logic.
`Sources/BarView.swift`, `Sources/Walk.swift`, `Sources/MovieView.swift` only if a concrete G08-owned lifecycle defect is found.
Read-only: `EventScene.swift`, `EndingScene.swift`, `CreditsScene.swift`, G06 UI files, `MatchUI.swift`, `FrontEnd.swift`.

## Goals
1. **Transition lifecycle audit:** verify `clearStage()` on current main cancels/releases every overlay/director owner before building the next screen: `EndingDirector`/`CreditsController` (G05), `eventScene` (G04), G06 `g06DebugHold`/toast/trick list/tutorial/first-help controllers, WB tree timers/animations, `MovieView`, walk/bar stage loops, TouchCatcher, `searchScene`, `remoteTouches`. Check ordering/state (`runPrepared`, `debugScreen`, `screenToken`, `titleTree`, etc.) for leaks or stale callbacks across bar ↔ walk ↔ search ↔ match ↔ event ↔ ending ↔ title.
2. **G08 preservation:** verify G08 intro/bar/walk/glass stage wiring, `applyDebugFamAnim`, wave/glass markers, FOV/speed/look-sens settings plumbing, and `dgRunnerWasRunning`/deferred resume hooks still intact after merges; fix concrete defects only within scope.
3. **Deliverable:** `H12_G08_FLOW_LIFECYCLE.md`: lifecycle matrix (`screen/owner → created → cleared/cancelled at clearStage` with `file:line`), fixes made (`file:line` + why), static checks, Mac wave-4 regression checklist (bar→walk→search→match→event→ending→title transitions; repeated visits no leak).

## Rules / verification
- Work only in `C:\agent-kit`; never touch `.agent/queue.json`, `.agent/current-task.json`, task-progress files (`task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`); no GitHub repos/push/uploads; no secrets.
- Windows has no Swift/Xcode: static checks only; mark compile/simulator checks **PENDING MAC**.
- Minimal evidence-backed edits only. Save report early/often; finish with a concise summary.
