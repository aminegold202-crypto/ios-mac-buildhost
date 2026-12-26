# Task UE20 — UE rewrite 20: bar shaders, bar view and walk controller

- **Unit:** UE20 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-1 (queued second task after primary UE01). **Report file:** `UE20_BAR_VIEW_WALK_SHADERS.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/BarShaders.swift` (544 lines), `Sources/BarView.swift` (818 lines), `Sources/Walk.swift` (443 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGBarShaders.h`, `DGBarShaders.cpp`, `DGBarView.h`, `DGBarView.cpp`, `DGWalk.h`, `DGWalk.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `BarShaders.swift` (all uniform structs + Metal kernel/vertex/fragment sources) into `DGBarShaders` UE uniform structs and documented UE material/shader parameter translations, preserving math/constants.
- Translate `BarView.swift` (`FamMove`, `FamMoviePlayer`, `BarStageView: MTKView`, `FamAnimInfo`, `FamAnimDB`) into `FDGBarView` + UE viewport/Slate host using MediaAssets for Fam videos; preserve Fam animation data/moves, frame/touch handling, suspend/resume.
- Translate `Walk.swift` (`WalkGrid`, `BarWalkController`) into `FDGWalk` using UE math/input/timers: walkability grid, movement/look, `LookSensitivity`, `SearchFOV`, `SearchSpeed` settings, collision/end trigger, remote touch, suspend/resume.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- Original `Resources/data/{FamAnim.json,FamMouth.json}`, `Resources/data/Game/Gameplay/Character/*`, `reference/bar-json/{bar_walk.json,bar_layout.json,bar_assets.json}`, `context/evidence-ledger.md` (walk lighting/FOV/camera rigs/Fam animation frames), `context/v12-settings-ui-notes.md` (setting defaults/effects).
- Compare FamAnim moves/keyframes, walk grid cells, FOV/speed/sensitivity formulas with original data; note missing Fam/bar video or textures `PENDING ASSET` and runtime parity `PENDING MAC`.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE20_BAR_VIEW_WALK_SHADERS.md` early and often in `C:\agent-kit\UE20_BAR_VIEW_WALK_SHADERS.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
