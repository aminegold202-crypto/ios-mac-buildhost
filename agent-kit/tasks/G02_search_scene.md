# Task G02 — Search mode A: 3D exploration scene, player/camera, interaction (overall-faithful package)

- **Unit:** G02 (overall-fidelity package; NOT part of the v1.2 20-unit / F-series ledger; never count in task4 X/20)
- **Agent role:** coding agent on Windows RDP (`C:\agent-kit`, no Xcode/simulator/device)
- **Report file:** `G02_SEARCH_SCENE.md` (workspace root)
- **Ownership:** You own G02 only. Do NOT touch task*.txt, fuction.txt, overall.txt, set-progress.sh, queue/current-task files; do not assign/queue units. Do not edit `Flow.swift`/`MatchUI.swift` unless strictly additive/necessary; G03 owns search UI/rules + Flow integration.

## Goal
Implement the missing Search/exploration 3D scene (bar/venue exploration between matches): real environment rendering, first-person camera/look/walk, collision/walk bounds, interact points, prop states (bottles/glasses/rabbits/souls/keys) as in the original game. Replace the current "Search stand-in" at scene level (G03 integrates the flow).

## Reference material (workspace)
- C++ reference: `reference/reflux-player/Player/Source/DrunkenGoddess/DGSearch.cpp/.h`, `DGStage.cpp/.h`, `DGMatch.cpp`, `DGShot.cpp/.h`, `DGFemme.cpp/.h`, `DGAura.cpp`, `DGFirefly.cpp`, `DGScreen.cpp`, `DGTouch.cpp`, `DGPublic.cpp`.
- Data: `Resources/data/Game/Gameplay/Search/**` (`Data_PlayerSearch.json`, input mappings), `Resources/data/Game/Gameplay/Prop/**`, `Resources/data/Game/Gameplay/MainGame/**` (level/prop/interact point data), `reference/bar-json/bar_walk.json`, `bar_layout.json`, `bar_assets.json`, `bar_ok.json` etc, `reference/resources-manifest.txt`, `Resources/wb/WB_MainGame_SelectGlassGuide.json`, `WB_InteractInputButton.json`, `WB_Guide_Button.json`.
- Current port: `Sources/BarRenderer.swift`, `BarShaders.swift`, `BarView.swift`, `Flow.swift` (walk/search stand-in), `Settings.swift` (`searchFOV`, `searchSpeedScale`, `lookSens`, `specialEffect`), `WBView.swift`, `Widgets.swift` (existing DGRemoteTouchable touch handling).
- Disclosures: `context/status.md`, `context/evidence-ledger.md` (current intro/bar Metal approximation; Search 3D previously out of v1.2 scope).

## Method
1. Extract from C++ + JSON the exact search scene structure/flow: spaces/rooms, player start points, bounds/walk graph or collision, camera/pitch limits, input (move/look/touch buttons), interaction raycast/range/candidates, prompt/target rules, prop placement and state toggles, camera FOV/motion (SearchFOV 70–110, SearchSpeed 50–130), SpecialEffect relevance, BGM/SE event hooks (if G01 AudioEngine API exists in Sources use it, else keep existing log/interface).
2. Implement new Swift/Metal files (e.g. `Sources/SearchScene.swift`, `SearchRenderer.swift`, `SearchTypes.swift`) reusing project conventions from `BarRenderer.swift`/`BarView.swift`:
   - `MTKView`-based renderer for search environments built from real data/resources listed in `reference/resources-manifest.txt` (actual texture/material names from `bar_assets.json`/`Resources/bar/...`; do not invent art).
   - First-person controller with keyboard/touch/look input, collision/walk bounds, FOV from `Settings.searchFOV`, speed scale from `Settings.searchSpeedScale`, sensitivity from `Settings.lookSens`, pause support (freeze when game menu pauses).
   - Interact point queries with raycast/range and target state; emits events/callbacks to a higher-level controller (G03) for bottle/glass/rabbit/soul/key/item interactions.
   - Prop state rendering (bottles/glasses present/removed, states) and scene transitions/place selection as evidenced.
   - Expose a clean API/protocol (`SearchSceneControlling`, `SearchSceneDelegate`, `startSearch(place:)`, `setPaused`, `setSpecialEffectEnabled`, etc.) documented in the report so G03 can host it without merge conflicts.
3. If required original 3D data/assets are absent from `Resources/`, use what exists (`Resources/bar/*`, `reference/bar-json/*`); explicitly list missing assets as **PENDING ASSET/MAIN** and avoid fake/simplified placeholder art presented as final. Where the Metal approximation differs from UE original, disclose exact gaps.
4. Static checks on Windows only: syntax/delimiter scan, grep symbols, validate JSON. Mark `xcrun swiftc -parse Sources/*.swift`, simulator build/run/screenshots as **PENDING MAC**.

## Deliverables
- Source files in `Sources/` implementing the scene/controller as above (additive; no Flow rewrite).
- `G02_SEARCH_SCENE.md` updated early/often: C++/data evidence table (`file:line`), API contract for G03, files changed, static checks, PENDING MAC (compile + sim walk/interact shots), PENDING ASSET list, fidelity disclosures.
- Finish with concise summary.
