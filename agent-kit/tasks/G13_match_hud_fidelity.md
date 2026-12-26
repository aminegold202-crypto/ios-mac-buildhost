# Task G13 — Match HUD 2D layout / widget / animation fidelity (overall-faithful package)

- **Unit:** G13 (overall-fidelity package; NOT part of the v1.2 20-unit / F-series ledger; never count in task4 X/20)
- **Agent role:** coding agent on Windows RDP (`C:\agent-kit`, no Xcode/simulator/device)
- **Report file:** `G13_MATCH_HUD_FIDELITY.md` (workspace root)
- **Ownership:** You own G13 only. Do NOT touch task*.txt, fuction.txt, overall.txt, set-progress.sh, queue/current-task files; do not assign/queue units. Do not change rule math (G12/G07), board 3D VFX/assets or missing-asset fallbacks (G07), meta screens/save (G06), event runtime (G04), 3D intro/bar renderer (G08), search UI (G03), text table system (G10).

## Goal
Bring the match HUD's 2D layout, widget hierarchy, states and animations in line with original WB data + C++ UI behavior: round/level/turn indicators, score/result panels, bottle/alcohol meters, hand/card tray framing, Change/Lock In buttons and states, banners/toasts/dialogues, draw/drink/result panels, tutorial overlays, and the transitions between them.

## Reference material (workspace)
- Reference: `reference/reflux-player/Player/Source/DrunkenGoddess/DGMatchUI.cpp/.h`, `DGMatch.cpp/.h`, `DGUI.cpp/.h`, `DGScreen.cpp/.h`, `DGScript.cpp/.h`, `DGWidget*`/UI widget files in the recovered source tree, `DGPublic.cpp`.
- Data/resources: `Resources/wb/WB_MainGame*.json` (list every file via `ls Resources/wb | grep -i MainGame`), `WB_GameMenu*.json` (read-only), `WB_Tutorial*` / guide/button WB JSONs, `Resources/data/Game/Gameplay/MainGame/**`, `Resources/data/Scripts.json`, `Resources/text/Battle.json`/`Drink.json`, `reference/resources-manifest.txt`.
- Current port: `Sources/MatchUI.swift`, `MatchFlowUI.swift`, `MatchCards.swift`, `MatchWorld.swift` (UI layer only), `WBView.swift`, `Widgets.swift`, `Anim.swift`, `WB.swift`.
- Disclosures: `context/status.md`, `context/evidence-ledger.md`, F-series reports present in workspace (`F04_MATCH_GAPS.md`, `F11`, `F12`, `F13`, `F14`).

## Method
1. Inventory every match-HUD widget/WB asset against `Sources/` references: WB file, original trigger/state, layout anchors/sizes/colors/fonts from JSON/C++, current implementation (`file:line`), status and concrete deviations. Mark unreferenced match-HUD WB JSONs and unused widgets explicitly.
2. Implement evidenced layout/state/animation fixes in a scoped new file (e.g. `Sources/MatchHudUI.swift`) or minimal edits to existing HUD widget construction. Use real WB JSON trees/Layout data and existing `WBView`/`Widgets` primitives; match anchors, multi-resolution scaling, visibility rules, interaction hit areas, button states (enabled/disabled/hover/pressed), badge/score counters, banners/toasts and animation timings from evidence.
3. Keep accepted match logic and debug hooks (`DG_*` scenario hooks, `rule_change()==false` path) untouched; do not introduce placeholder art. Missing binary assets (frames/sprites) must be listed as **PENDING ASSET** with exact original names — never fake them. Where a widget is shared with other agents' scopes (e.g. `WB_GameMenu`), only read/reference it.
4. Static checks on Windows only: Swift delimiter/syntax scan, JSON validation, symbol/grep proofs. Mark `xcrun swiftc -parse`, simulator build/screenshots as **PENDING MAC**.

## Deliverables
- Source files/edits + `G13_MATCH_HUD_FIDELITY.md` updated early/often: inventory/deviation table with evidence, files changed (`file:line`), static checks, PENDING MAC screenshot checklist, PENDING ASSET/disclosures.
- Finish with a concise summary.
