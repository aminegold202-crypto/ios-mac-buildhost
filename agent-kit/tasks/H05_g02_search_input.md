# Task H05 — G02 search scene: walk/look drag + debug hook + settings audit (follow-up)

- **Unit:** H05 (overall-fidelity follow-up; NOT a G package, NOT part of v1.2 20-unit / F ledger; never count in task4 X/20)
- **Owner:** agent-5 (G02 owner). **Report file:** `H05_G02_SEARCH_INPUT.md` (workspace root)
- **Canonical base:** main `ccb606a` — G01–G14 merged EXCEPT G03 (agent-13 owns G03: do NOT edit `SearchRules/SearchSceneProtocol/SearchScript/SearchMode/SearchUI`). Your workspace Sources were refreshed to `ccb606a`; ignore any older snapshot in old reports.

## Scope (edit only these files)
`Sources/SearchScene.swift`, `Sources/SearchStageView.swift`, `Sources/SearchRenderer.swift`, `Sources/SearchTypes.swift`, `Sources/SearchShaders.swift`.
Read-only: `Flow.swift` (`showSearchScene`, `DG_WALK*`), `Walk.swift` (G08), `Settings.swift`. If root cause is in Flow/WBView remote touch bridge, report exact patch instead of editing (agent-10/H10 owns `dgRemoteTouch`/`DGControl.swift`).

## Goals
1. **Drag/look input:** trace the full search-scene touch path (`SearchStageView`/`SearchScene` touchesBegan/Moved/Ended, `DGRemoteTouchable` conformance, coordinate conversion, look sensitivity/invert/settings). Mac wave 2 reported simulator `/touch` drag produced no logged pose change — determine whether the handler is missing, ignores remote touches, has a coordinate/layout bug, or simply lacks telemetry; fix what is in scope.
2. **Observable hooks:** ensure `DG_SCREEN=search DG_STEP=...` plus drags/logs make pose changes observable (add rate-limited `dgLog("SearchScene: pose yaw= pitch= pos= ...")` on drag/look if missing). Confirm FOV/Speed/LookSens/specialEffect settings and `DG_WALKFOV/DG_WALKSPEED/DG_WALKPOS/DG_WALKLOOK/DG_WALKAUTO` hooks cover the search scene where original behavior expects them (document what exists vs missing).
3. **Interact points / prop state API:** statically verify search interact prompts/prop-state API entry points exist and are callable from a search session host (coordinate with G03's `SearchSceneProtocol.swift` seam; do not modify G03 files).
4. **Deliverable:** `H05_G02_SEARCH_INPUT.md`: root-cause analysis, fixes (`file:line` + why), static checks, exact Mac wave-4 verification steps/screenshots, residual gaps (PENDING MAC / PENDING ASSET).

## Rules / verification
- Work only in `C:\agent-kit`; never touch `.agent/queue.json`, `.agent/current-task.json`, task-progress files (`task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`); no GitHub repos/push/uploads; no secrets.
- Windows has no Swift/Xcode: static checks only; mark compile/simulator checks **PENDING MAC**.
- Minimal evidence-backed edits only; no invented assets/behavior. Save report early/often; finish with a concise summary.
