# Task UE05 — UE rewrite 05: WB layout model, animation, drawing widgets

- **Unit:** UE05 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-5. **Report file:** `UE05_WB_LAYOUT_WIDGETS.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/WB.swift` (224 lines), `Sources/Anim.swift` (60 lines), `Sources/Widgets.swift` (453 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGWBLayout.h`, `DGWBLayout.cpp`, `DGAnim.h`, `DGAnim.cpp`, `DGWidgets.h`, `DGWidgets.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `WB.swift` (`WBNode`, `WBScreenDef`, `mergeDeep`, `WBStore`) into `FDGWBLayout`/`FDGWBStore`: parse all 99 `Resources/wb/*.json` screens, deep-merge inheritance, node types/properties/children/order/page state; preserve all screen names and property keys.
- Translate `Anim.swift` (`RenderTransformState`, `curveValue`, `AnimPlay`) into `FDGAnim`: keyframe curves/easing, time stepping and transform composition used by WB animations.
- Translate `Widgets.swift` (`drawStr`, `textShadow`, `drawImage`, `drawHandCrop`, `Res` drawing helpers, `StoryText`, `FrameMovieView`, `HandSpec`, `HandsOverlay`, `StoryButton`) into `FDGWidgets` Slate drawing helpers/widgets: text run/alignment/shadow, image fit/flip/alpha, hand crop masks, typewriter story text, frame movie, button touch states. Keep `STAGE_SIZE` 1920×1080 scale semantics.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- `Resources/wb` all 99 screens: list screen names + node counts/types and verify the loader handles every property/type present; record counts.
- `context/v12-inventory.md` (WB_Setting rows/WB_MainGame widget names), `context/v12-settings-ui-notes.md`, `Resources/text` font/label keys; compare drawing sizes/anchors/pivots/fonts with original WB values.
- Record any WB node property in the original 99 JSONs not present in Swift and either implement it in UE or explicitly disclose it.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE05_WB_LAYOUT_WIDGETS.md` early and often in `C:\agent-kit\UE05_WB_LAYOUT_WIDGETS.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
