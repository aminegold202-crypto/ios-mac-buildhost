# Task G06 — Meta/progression screens + faithful save/continue (overall-faithful package)

- **Unit:** G06 (overall-fidelity package; NOT part of the v1.2 20-unit / F-series ledger; never count in task4 X/20)
- **Agent role:** coding agent on Windows RDP (`C:\agent-kit`, no Xcode/simulator/device)
- **Report file:** `G06_META_SCREENS_SAVE.md` (workspace root)
- **Ownership:** You own G06 only. Do NOT touch task*.txt, fuction.txt, overall.txt, set-progress.sh, queue/current-task files; do not assign/queue units. Do not alter U14 game-menu functions or accepted match rules except minimal wiring.

## Goal
Implement the remaining unreferenced meta/progression screens and replace the save/continue stand-in with faithful persistence and resume points.

## Scope / evidence (workspace)
- Unreferenced WB widgets to verify and implement as evidenced: `WB_TrickList` (game-menu button `TrickListButton` currently log-only in `MatchUI.swift`), `WB_TipsList`, `WB_SoulResult`, `WB_SoulResult_*` (soul popup/result variants), `WB_ItemGet`, `WB_RewardAcceptDialogue`, `WB_SharedDialogue`, `WB_MessageBlackBelt`, `WB_CardBurnFX`, `WB_ApproachMessage`, `WB_FamTrickHelpDialog` (check current sources for any now-implemented ones; report each referenced vs missing), plus any other unreferenced `WB_*.json` discovered by comparing `Resources/wb/*.json` against grep of `Sources/*.swift`.
- C++ reference: `reference/reflux-player/Player/Source/DrunkenGoddess/DGMenus.cpp/.h`, `DGMatchUI.cpp/.h`, `DGRules.cpp/.h`, `DGScript.cpp/.h`, `DGLua.cpp/.h`, `DGData.cpp/.h`, `DGScreen.cpp/.h`, `DGUI.cpp/.h`, `DGSave*` (search for save/load/persistence code across reference if present).
- Data: `Resources/data/Game/Gameplay/MainGame/**` (`Soul`, `Tips`, `KeyItem`, `Deck`, `Level`, `Other`), `Scripts.json` (soul/trick/item reward scripts), `Seq.json`, `pack_data` JSON.
- Current port: `Sources/Flow.swift` (continue/save stand-in; `continueRun` resumes in match per disclosure), `MatchUI.swift` (TrickListButton stub, soul/round UI, save state), `Rules.swift` (souls/tips/decks), `GameData.swift`, `WBView.swift`, `Widgets.swift`, `Settings.swift`/`SettingsUI.swift` (persistence patterns).

## Method
1. Inventory each screen/widget: find its original trigger, data source, layout/tree (from WB JSON + C++), shown/hidden condition, inputs, and resulting state changes; table with `file:line` evidence and current-port status.
2. Implement the screens in new Swift files (e.g. `Sources/MetaScreens.swift`, `TrickListUI.swift`, `TipsUI.swift`, `SoulResultUI.swift`, `ItemRewardUI.swift`, `SaveSystem.swift`) rendering real WB trees through existing `WBView`/`Widgets` patterns:
   - TrickList (from game menu `TrickListButton` and any other original entry), TipsList, SoulResult/soul acquisition popups, ItemGet, RewardAcceptDialogue, SharedDialogue/MessageBlackBelt/ApproachMessage where triggered, CardBurnFX/ItemGet animations using real frame assets if present (if binary assets missing, disclose PENDING ASSET; do not fake).
   - Wire each trigger at the same logical place as original C++/scripts; keep U14 pause/menu semantics (opening a screen from pause pauses game; Back returns to same state).
3. Faithful save/continue: derive original saved state semantics from C++/data (flags, chapter/event progress, level, souls/tricks, tips, items/keys, deck/run state, settings/endings if evidenced). Implement serialization/restore + Continue path so relaunch resumes at the original resume point (e.g., bar/search/match state as evidenced) instead of the current match-only stand-in. Preserve existing Settings keys and migration behavior; disclose any state that cannot be reconstructed due missing evidence/assets.
4. Static checks on Windows only (delimiter/syntax scan, JSON validation); mark `xcrun swiftc -parse`, simulator build/screens as **PENDING MAC**.

## Deliverables
- New source files + minimal hooks + `G06_META_SCREENS_SAVE.md` updated early/often: screen inventory table (WB, trigger, evidence, status), save field matrix, files changed (`file:line`), static checks, PENDING MAC test plan/screenshots, PENDING ASSET/disclosures.
- Finish with concise summary.
