# Task UE02 — UE rewrite 02: bootstrap, settings, save, progression, platform

- **Unit:** UE02 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-2. **Report file:** `UE02_BOOTSTRAP_SETTINGS_SAVE.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/main.swift` (26 lines), `Sources/Settings.swift` (462 lines), `Sources/SaveSystem.swift` (96 lines), `Sources/Progression.swift` (147 lines), `Sources/PlatformLifecycle.swift` (247 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGGameInstance.h`, `DGGameInstance.cpp`, `DGSettings.h`, `DGSettings.cpp`, `DGSaveGame.h`, `DGSaveGame.cpp`, `DGProgression.h`, `DGProgression.cpp`, `DGPlatform.h`, `DGPlatform.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `main.swift` app bootstrap/lifecycle into the existing UE skeleton `UDGGameInstance` (`DGGameInstance.h/.cpp`) plus `FDGPlatform`: launch order, boot screen entry, suspend/resume/background/foreground notifications via `FPlatformMisc`/`FCoreDelegates`/`UGameInstance`; keep `ADGGameMode::StartPlay` → `UDGGameInstance::StartGame()` working.
- Translate `Settings.swift` completely into `UDGSettings`: `DGSet` 16 entries in exact order/raw values, defaults `[2,0,4,1,1,100,100,100,100,0,30,0,0,1,80,100]`, ranges, option lists, 15 languages, labels/help, clamp/sanitize, derived getters (`frameRate`, `vSync`, `textSpeed`, `lookSens`, `searchFOV`, `searchSpeed`, volume scalars), persistence (`dg.settings.v`, `dg.settings.lang`) via UE config/JSON, and the v12 self-test checks as UE log/test helpers.
- Translate `SaveSystem.swift` (resume-point classification, `g06RunInProgress`, save toast hook, install/summary/log helpers, `G06ResumePoint`) into `FDGSaveSystem`/`UDGSaveGame` using JSON save files under UE `Saved/` with the same logical keys/semantics.
- Translate `Progression.swift` (gauge model/formulas, difficulty preview/focus card, challenge unlock/seen/wins, continue/new-game labels, overwrite message, reset/play helpers, ending achieves/list, challenge round advance, help strings) into `FDGProgression`, resolving strings through `FDGTextDB` keys.
- Translate `PlatformLifecycle.swift` (`DGPlatformSuspendable`, `PlatformLifecycle`) into `FDGPlatform` coordinator preserving registration/notification order and suspend/resume callbacks used by MatchUI/Bar/Search/Movie.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- `context/v12-settings-ui-notes.md` + `context/v12-inventory.md` (`EDGSet` order/defaults/ranges/usage formulas, 1.0.1 new rows) vs `Settings.swift` table-by-table (all 16 slots, defaults, ranges, option counts).
- `context/v12-delta-evidence.md` (1.0.1/1.0.2 deltas, zh-Hant strings), `Resources/wb/WB_Setting*.json` row IDs, `Resources/text/{System,UI,Help}.json` keys used by Settings/Progression.
- Original gameplay data under `Resources/data/Game/Gameplay/MainGame/*` for level/XP/difficulty formulas referenced by Progression; `context/status.md` for verified save/continue behavior. Record every formula comparison and any Swift deviation fixed.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE02_BOOTSTRAP_SETTINGS_SAVE.md` early and often in `C:\agent-kit\UE02_BOOTSTRAP_SETTINGS_SAVE.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
