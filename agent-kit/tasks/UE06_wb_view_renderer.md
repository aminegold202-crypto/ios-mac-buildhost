# Task UE06 — UE rewrite 06: WB tree view/renderer (WBView.swift)

- **Unit:** UE06 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-6. **Report file:** `UE06_WB_VIEW_RENDERER.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/WBView.swift` (1999 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGWBRender.h`, `DGWBRender.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `WBView.swift` (`WBNodeView`, `HandAnim`, `WBTreeView`, `FrameMovie`, `ChromaKey`) into UE Slate widgets/painters (`SDGWBTreeView`/`FDGWBNodeView`): node rendering (image, text, nine-slice, buttons, scroll, toggle, slider, nav, option lists), transforms/animations, visibility/collapsed logic, hit-testing/touch routing, page transitions, remote touch, suspend/resume, frame movie/chroma key.
- Preserve `STAGE_SIZE` (1920×1080) layout scaling, node state setters/getters (text, selected, value, visibility, enabled), callbacks/events, and the show/hide/close semantics that SettingsUI, MatchUI, Flow, FrontEnd depend on.
- Document the public UE API in the report so UE05/UE08/UE09/UE11/UE13/UE14 integrate cleanly; use callbacks/delegates equivalent to Swift closures.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- `Resources/wb` screens: verify node types, anchor/pivot/layout math, text/font keys and interactive states against original JSONs; record counts by widget type.
- `context/v12-inventory.md` (WB_Setting rows, WB_MainGame widgets, dynamic pages), `context/v12-settings-ui-notes.md`, `context/evidence-ledger.md` (chroma-key/fam overlay facts), `Resources/text` keys.
- List any Swift simplification/approximation vs original WB data and fix in UE where original data is available.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE06_WB_VIEW_RENDERER.md` early and often in `C:\agent-kit\UE06_WB_VIEW_RENDERER.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
