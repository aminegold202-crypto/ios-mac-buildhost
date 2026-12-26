# Task G07 — Match + asset fidelity residue (overall-faithful package)

- **Unit:** G07 (overall-fidelity package; NOT part of the v1.2 20-unit / F-series ledger; never count in task4 X/20)
- **Agent role:** coding agent on Windows RDP (`C:\agent-kit`, no Xcode/simulator/device)
- **Report file:** `G07_MATCH_ASSET_FIDELITY.md` (workspace root)
- **Ownership:** You own G07 only. Do NOT touch task*.txt, fuction.txt, overall.txt, set-progress.sh, queue/current-task files; do not assign/queue units. Do not alter U14 game-menu functions or accepted U17 rule math; keep changes minimal and documented.

## Goal
Close remaining match/asset fidelity gaps disclosed by v1.2 reports: missing/fallback match widgets & media, board 3D VFX/liquid/glow approximations, `rule_change()==false` behavior, and open F-series findings (`F04`, `F09`, `F11`, `F14`).

## Evidence / reference (workspace)
- F-series reports present in workspace (`F02_BAR_DISCLOSURES.md`, `F07_DOCS_SYNC_A.md`, `F11_MATCH_RULES_EFFECTS_AUDIT.md`, etc.) and `context/status.md`, `context/evidence-ledger.md`; v1.2/follow-up disclosures:
  - missing movies/assets: `MP_MainGame_Runskill` movie (card films use icon stand-in), missing `DG_Pick` WB widget, missing `T2DArray_Choise_*` hand assets, `M_UI_BurnFireField`, `MI_Boot_Fam_ChromaKey`; verify current availability in `reference/resources-manifest.txt` vs `Sources/` fallbacks.
  - `WB_MainGame_RunSkill.json` present; `WB_CardBurnFX`, etc. referenced in G06 — do not duplicate G06 screen work; focus match-scene/board VFX.
  - board effects/liquid/glow approximations in `MatchUI.swift` / `MatchWorld.swift` / `MatchCards.swift` / `BarRenderer.swift`; special effect gating (`F03` fixed only partly); `rule_change()==false` remaining.
- C++ reference: `reference/reflux-player/Player/Source/DrunkenGoddess/DGMatch.cpp`, `DGMatchUI.cpp/.h`, `DGAura.cpp/.h`, `DGFirefly.cpp/.h`, `DGFemme.cpp/.h`, `DGShot.cpp/.h`, `DGStage.cpp/.h`, `DGRules.cpp/.h`, `DGScript.cpp/.h`, `DGAssets.cpp/.h`.
- Data/resources: `Resources/data/Game/Gameplay/MainGame/**` (Level/Deck/Drink/Soul/Rules/Other), `Resources/wb/WB_MainGame*.json`, `WB_MainGame_RunSkill.json`, `Resources/data/Scripts.json` (`CS_Battle_*`), `reference/resources-manifest.txt` (actual media/asset availability), `Sources/MatchUI.swift`, `MatchWorld.swift`, `MatchCards.swift`, `MatchFlowUI.swift`, `WBView.swift`, `BarRenderer.swift`, `BarShaders.swift`, `Rules.swift`.

## Method
1. Verify current status of each disclosure against current `Sources/` and `reference/resources-manifest.txt`; produce a gap table (gap, evidence file:line, original expectation from C++/JSON, current fallback, asset availability, fix plan).
2. Implement evidenced fixes in `Sources/`:
   - Play `MP_MainGame_Runskill` / RunSkill movie or real `WB_MainGame_RunSkill` animation when source asset exists; if binary asset truly missing, implement missing-asset handling and document exact required asset (no fake substitutions presented as original).
   - `DG_Pick` / glass pick widget and `T2DArray_Choise_*` hand assets: render real WB/data-driven visuals when assets exist; otherwise keep disclosed safe fallback and list PENDING ASSET.
   - Board VFX/liquid/glow: improve `MatchWorld`/`MatchUI`/`BarRenderer` effects gating and visuals to match original C++ (`DGMatchUI`/`DGAura` etc.) and respect `Settings.specialEffect`; fix `rule_change()==false` path per `DGRules.cpp`.
   - Address remaining open items from F04/F09/F11/F14 that are safe and evidenced (no broad refactors).
3. Preserve completed U17 match E2E behavior and debug hooks; run static checks on Windows only; mark `xcrun swiftc -parse`, simulator build/E2E/screenshots as **PENDING MAC**.

## Deliverables
- Source edits + `G07_MATCH_ASSET_FIDELITY.md` updated early/often: gap table with evidence, files changed (`file:line`), asset availability/PENDING ASSET list, static checks, PENDING MAC verification checklist, disclosures.
- Finish with concise summary.
