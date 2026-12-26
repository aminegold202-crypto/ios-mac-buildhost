# Task UE19 — UE rewrite 19: bar data and scene renderer

- **Unit:** UE19 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-12 (queued second task after primary UE12). **Report file:** `UE19_BAR_DATA_RENDERER.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/BarData.swift` (548 lines), `Sources/BarRenderer.swift` (1576 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGBarData.h`, `DGBarData.cpp`, `DGBarRenderer.h`, `DGBarRenderer.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `BarData.swift` (helpers, `ueQuatFromRotator`, `ueToGltfQuat/Point/Scale`, `ueModelMatrix`, `gltfQuat`, `normalMatrix`, `BarActorDef`, `BarLightDef`, `BarLayoutData`, `BarTexRef`, `BarMaterialDef`, `BarAssetsData`, `BarTextureStore`, `BarPrim`, `BarMesh`, `BarMeshLoader`) into `DGBarData` with exact UE↔glTF math.
- Translate `BarRenderer.swift` (`dgLog`, uniform structs, `BarMaterial`, `BarDrawable`, `BarGlassDraw`, `BarDrawState`, `BarRenderer` passes: bottle cards/backlights/Fam billboard/DOF/post/glass/vignette/EV+MG lighting) into `DGBarRenderer` UE scene/renderer classes; preserve all constants, tints, exposure formulas, camera rigs and passes; document UE material/shader mapping.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- `reference/bar-json/bar_layout.json` (310 actors, 316 EV / 301 MG drawables, 15 lights, tags Light_Event000/Light_MainGame, camera/FOV), `bar_assets.json`, `bar_orig_mats.json`, `bar_meta.json`, `bar_walk.json`; compare actor/light counts and specific verified values.
- `context/evidence-ledger.md` verified original UE facts (camera rig offsets, FOV 70/90, bottle cards, backlight positions, tints/alpha, DOF, exposure, vignette, fam dim/chroma); `context/v12-inventory.md`; list missing assets `PENDING ASSET` and GPU/runtime parity `PENDING MAC`.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE19_BAR_DATA_RENDERER.md` early and often in `C:\agent-kit\UE19_BAR_DATA_RENDERER.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
