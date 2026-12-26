# Task UE17 — UE rewrite 17: search mode types and scene controller

- **Unit:** UE17 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-11 (queued second task after primary UE11). **Report file:** `UE17_SEARCH_SCENE.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/SearchTypes.swift` (621 lines), `Sources/SearchScene.swift` (916 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGSearchTypes.h`, `DGSearchTypes.cpp`, `DGSearchScene.h`, `DGSearchScene.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `SearchTypes.swift` completely into `DGSearchTypes`: `SearchPose`, `SearchPlace`, `SearchTagPose`, `SearchKeys`, `SearchSpot`, `SearchRabbitSpot`, `SearchSoulCategory`, `SearchInteractKind`, `SearchInteractDef`, `SearchPoints`, `SearchAim`, `SearchPropState`, `SearchOutlineEntry`, `SearchOutline`, `SearchSpriteSpec`, `SearchSprites`, `SearchRenderRequest`, `SearchSceneDelegate`, `SearchSceneControlling` and extension defaults; preserve every numeric/string/coordinate table.
- Translate `SearchScene.swift` (`SearchSceneController`, `SearchCamera`) into `FDGSearchScene`: movement/look/camera pose, interaction/aim, prop state/outline, dialogue/delegate events, remote touch, host hooks and timers. Replace UIKit/touch with UE input/Slate and use `FDGSearchTypes` data.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- Original `Resources/data/Game/Gameplay/Search/*`, `Gameplay/Prop/*`, `Gameplay/Input/*`, `Gameplay/Character/*`, `Resources/data/{Seq.json,Scripts.json}` search events, `reference/bar-json/{bar_layout.json,bar_walk.json}` where reused, `context/status.md`, `context/v12-inventory.md`.
- Compare every spot/point/interact/sprite coordinate and ID with original data; run Python consistency checks. Note missing 3D search assets as `PENDING ASSET`.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE17_SEARCH_SCENE.md` early and often in `C:\agent-kit\UE17_SEARCH_SCENE.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
