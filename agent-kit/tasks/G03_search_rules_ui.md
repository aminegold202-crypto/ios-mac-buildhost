# Task G03 — Search mode B: search UI/rules + match-loop integration (overall-faithful package)

- **Unit:** G03 (overall-fidelity package; NOT part of the v1.2 20-unit / F-series ledger; never count in task4 X/20)
- **Agent role:** coding agent on Windows RDP (`C:\agent-kit`, no Xcode/simulator/device)
- **Report file:** `G03_SEARCH_RULES_UI.md` (workspace root)
- **Ownership:** You own G03 only. Do NOT touch task*.txt, fuction.txt, overall.txt, set-progress.sh, queue/current-task files; do not assign/queue units. G02 owns `SearchScene*.swift`; integrate through its API if present in workspace, otherwise define the protocol and note integration seam.

## Goal
Implement the missing Search gameplay loop: search-phase rules, UI screens/dialogues, rewards (coins/keys/items/souls/rabbits), battle trigger → search results → next match flow, replacing the current Flow "Search stand-in" while preserving verified opening and match behavior.

## Reference material (workspace)
- C++ reference: `reference/reflux-player/Player/Source/DrunkenGoddess/DGSearch.cpp/.h`, `DGRules.cpp/.h`, `DGScript.cpp/.h`, `DGLua.cpp/.h`, `DGMenus.cpp/.h`, `DGUI.cpp/.h`, `DGMatch.cpp`, `DGData.cpp/.h`, `DGScreen.cpp`.
- Data: `Resources/data/Scripts.json` (all `CS_Search_*`, `CS_Search_BarDrink_*`, `CS_Battle_*` transitions), `Seq.json`, `AuraPoints.json`, `Resources/data/Game/Gameplay/Search/**`, `MainGame/Soul/**`, `MainGame/KeyItem/**`, `MainGame/Tips/**`, `Resources/wb/*Search*` (`WB_SearchMode.json`, `WB_CommonDialogue_ForSearch.json`, `WB_SearchLevelRoundBanner.json` etc. — list all WB files used), `reference/resources-manifest.txt`.
- Current port: `Sources/Rules.swift` (existing `search_win`, `search_begin`, `soul_*`, `soul_acquire`, etc.), `Sources/Flow.swift` (`search_begin` stand-in, next-level/match loop), `Sources/MatchUI.swift` (game menu/Settings hook, WB rendering patterns), `Sources/WBView.swift`, `Widgets.swift`, `GameData.swift`, `Settings.swift`.

## Method
1. Build an evidence matrix from C++ reference + Scripts.json + data JSON for the complete search flow: entry condition/place selection, exploration controls/prompts, bottle/glass drink interactions (incl. voices/SE), rabbit spawning/catching, coin/key/item/soul acquisition rules and caps, dialogue/choice screens, challenge/level advance `search_win` logic, results/round transition, and next-match trigger condition (current disclosure: `Flow.swift` next level applies `level_advance` stand-in). Include `file:line` citations.
2. Implement search rules/state in new files (e.g. `Sources/SearchMode.swift`, `SearchRules.swift`) driven by real data tables (`Data_PlayerSearch.json`, `MainGame` JSON, `Scripts.json` search scripts); do not hardcode invented values. Reuse `Rules.swift` soul/search helpers where correct; keep accepted match rules untouched.
3. Implement search UI with real WB assets using existing `WBView`/`Widgets`/`MatchUI` patterns (new `Sources/SearchUI.swift` or similar): `WB_SearchMode`, prompts/interact button (`WB_InteractInputButton`), dialogue/choice overlays, result/reward toasts, pause compatibility with U14 `WB_GameMenu` (open/close returns to same search state).
4. Integrate host in `Flow.swift`: replace the search stand-in path (`search_begin`, `search_win`, level_advance) with the real search session using G02's scene API when available (`SearchSceneControlling`/delegate) — if G02 files are not yet present, define the protocol in `SearchSceneProtocol.swift` and document the merge seam. Full loop must be: opening/events → search → match → result → search/next event as original dictates. Preserve all existing `DG_*` debug env hooks and opening/match behavior.
5. Missing assets/rules: list anything not evidenced as **PENDING MAIN/MAC** explicitly; never invent reward numbers, dialogue text or UI. Static checks on Windows only (delimiter/syntax scan, JSON validation); mark `xcrun swiftc -parse`, simulator build/E2E/screenshots as **PENDING MAC**.

## Deliverables
- New source files + minimal Flow hook edits + `G03_SEARCH_RULES_UI.md` updated early/often: rule matrix with evidence, files changed (`file:line`), static checks, PENDING MAC test checklist (search loop E2E, dialogue, rewards, pause, next match), pending assets/disclosures.
- Finish with concise summary.
