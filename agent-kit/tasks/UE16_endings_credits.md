# Task UE16 — UE rewrite 16: endings and credits scenes

- **Unit:** UE16 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-3 (queued second task after primary UE03). **Report file:** `UE16_ENDINGS_CREDITS.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/CreditsScene.swift` (510 lines), `Sources/EndingScene.swift` (467 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGCreditsScene.h`, `DGCreditsScene.cpp`, `DGEndingScene.h`, `DGEndingScene.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `CreditsScene.swift` (`StaffRollCenterOverride`, `StaffRollData`, `RollRow`, `StaffRollClipView`, `CreditsController`) into `FDGCreditsScene`: parse original staff roll data, scrolling rows/centering overrides, clips/animations, finish callbacks.
- Translate `EndingScene.swift` (`EndingSpec`, `EndingCatalog`, `EndingGalleryStore`, `EndingHoldNext`, `EndingOverlay`, `EndingDirector`) into `FDGEndingScene`: ending specs/catalog, overlay/hold/next logic, gallery unlock/store persistence, callbacks.
- Use UE Slate/UMG widgets, media/texture handling and timers; preserve all ending IDs/catalog entries/text keys/persistence semantics.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- Original `Resources/data/Game/EventScript/StaffRoll/*`, ending events under `Resources/data/Game/EventScript/Event/*`, `Resources/text/{EndingCall,Event,UI}.json`, `Resources/wb` credits/ending screens, `context/v12-inventory.md`, `context/status.md`.
- Compare ending catalog/gallery unlock entries and credits text/order with original data. Missing movie/film assets are `PENDING ASSET`; record exact filenames.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE16_ENDINGS_CREDITS.md` early and often in `C:\agent-kit\UE16_ENDINGS_CREDITS.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
