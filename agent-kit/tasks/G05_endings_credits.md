# Task G05 — Endings, credits, staff roll + unlock persistence (overall-faithful package)

- **Unit:** G05 (overall-fidelity package; NOT part of the v1.2 20-unit / F-series ledger; never count in task4 X/20)
- **Agent role:** coding agent on Windows RDP (`C:\agent-kit`, no Xcode/simulator/device)
- **Report file:** `G05_ENDINGS_CREDITS.md` (workspace root)
- **Ownership:** You own G05 only. Do NOT touch task*.txt, fuction.txt, overall.txt, set-progress.sh, queue/current-task files; do not assign/queue units. Do not alter U14 game-menu functions; keep clear hooks for G04 event runtime.

## Goal
Implement real endings, credits/staff-roll and ending unlock persistence. Current port only sets an ending bit on game over ("native stand-in", `MatchUI.swift:1921`) and Credits button is a toast (`Flow.swift:400`).

## Reference material (workspace)
- C++ reference: `reference/reflux-player/Player/Source/DrunkenGoddess/DGMenus.cpp/.h`, `DGScreen.cpp/.h`, `DGUI.cpp/.h`, `DGScript.cpp/.h`, `DGLua.cpp/.h`, `DGData.cpp/.h`, `DGMatch.cpp`, `DGPublic.cpp`.
- Resources/data: `Resources/wb/WB_Ending.json`, `WB_Ending_Kari.json`, `WB_Credits.json`, related dumps; `Resources/data/Game/EventScript/StaffRoll/*.json` (`DT_StaffRoll`, `DT_StaffRoll_Ending`, `DA_StaffRoll*`), `Resources/data/Scripts.json` ending/credits scripts (`CS_EVENT_END*`, `CS_StaffRoll*`, `EVE_END*`, `Ending*`, `StaffRoll*`), `Resources/data/Game/EventScript/Event/**`, `reference/resources-manifest.txt` (check for ending movies/images in `native/Resources/bar` or others — list missing binaries).
- Current port: `MatchUI.swift` (game-over/ending stand-in around line 1921), `Flow.swift` (Credits button toast around line 400), `WBView.swift`, `Widgets.swift`, `GameData.swift`, `Settings.swift`.

## Method
1. From C++/data, document exact ending triggers/selection (which game state flags/conditions lead to which ending, incl. `WB_Ending_Kari` variant), ending scene sequence (text/images/movies/choices), credits staff-roll timing/scroll/data records, unlock/gallery behavior and persistence (which keys/what survives relaunch), and how Credits is reached from Title/menus. Include `file:line` evidence and any missing assets.
2. Implement real ending + credits scenes using real WB widgets/data (`Sources/EndingScene.swift`, `CreditsScene.swift` or similar):
   - Play ending resources (images/movies/text) from bundled Resources when present; if an original media asset is missing from the workspace, state **PENDING ASSET (main must supply)** with exact expected filename/source; never substitute placeholder art/text.
   - Staff roll driven by `DT_StaffRoll`/`DA_StaffRoll*` records with original scroll/timing; skip/finish input consistent with original UI.
   - Wire ending selection/trigger to game-over/clear state (coordinate with G04 hooks if present; otherwise expose `EndingDirector.triggerIfNeeded(...)` and call from the same places).
   - Replace `Flow.swift` Credits toast with real credits scene; wire any menu/gallery entry evidenced in C++/WB data.
   - Implement persistence for ending unlocks and any gallery flags using UserDefaults keys consistent with existing app persistence conventions (document keys; preserve Settings keys).
3. Static checks on Windows only (delimiter/syntax scan, JSON validation); mark `xcrun swiftc -parse`, simulator build/screenshots as **PENDING MAC**.

## Deliverables
- New source files + minimal MatchUI/Flow hooks + `G05_ENDINGS_CREDITS.md` updated early/often: trigger matrix + evidence, files changed (`file:line`), static checks, PENDING MAC checklist/screenshots to capture, PENDING ASSET list, disclosures.
- Finish with concise summary.
