# Task UE18 — UE rewrite 18: search renderer, shaders, HUD and view host

- **Unit:** UE18 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-5 (queued second task after primary UE05). **Report file:** `UE18_SEARCH_RENDERER_HUD.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/SearchRenderer.swift` (1049 lines), `Sources/SearchShaders.swift` (359 lines), `Sources/SearchHudUI.swift` (368 lines), `Sources/SearchStageView.swift` (84 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGSearchRenderer.h`, `DGSearchRenderer.cpp`, `DGSearchShaders.h`, `DGSearchShaders.cpp`, `DGSearchHudUI.h`, `DGSearchHudUI.cpp`, `DGSearchView.h`, `DGSearchView.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `SearchRenderer.swift` (`SearchMaterial`, `SearchDrawable`, `SearchSpriteLibrary`, `SearchRenderer` + extension) into `FDGSearchRenderer` using UE RHI/viewport or Slate 3D integration; preserve drawables/materials/sprite library/lighting/post math.
- Translate `SearchShaders.swift` (uniform structs `SearchFrameU`/`SearchObjectU`/`SearchLightU`/`SearchSpriteU`/`SearchPostU`, `SearchMatFlags`, all `SearchShaders` Metal source strings) into `DGSearchShaders` UE uniform structs + UE material/shader parameter definitions; keep every constant/math operation and document translation mapping.
- Translate `SearchHudUI.swift` (`G06SearchHudController`, `G06SearchBannerController`, `G06BlackBeltController`) into `FDGSearchHudUI` Slate/UMG widgets.
- Translate `SearchStageView.swift` (`SearchStageView: MTKView`) into `FDGSearchView` UE viewport/Slate host, render loop/delegate wiring.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- Original `Resources/wb` (WB_SearchMode, WB_Coin, WB_SearchLevelRoundBanner, WB_MessageBlackBelt etc.), `Resources/text` search keys, `reference/bar-json` where bar/search shares layout, `context/evidence-ledger.md`/`context/status.md` verified visual facts.
- Record shader uniform/constant comparison and `PENDING MAC` for GPU parity; note any missing search textures/assets `PENDING ASSET`.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE18_SEARCH_RENDERER_HUD.md` early and often in `C:\agent-kit\UE18_SEARCH_RENDERER_HUD.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
