# Task UE01 — UE rewrite 01: core data, tables, localization

- **Unit:** UE01 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-1. **Report file:** `UE01_CORE_DATA_LOCALIZATION.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/Core.swift` (279 lines), `Sources/GameData.swift` (422 lines), `Sources/Localization.swift` (138 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGCore.h`, `DGCore.cpp`, `DGData.h`, `DGData.cpp`, `DGLocalization.h`, `DGLocalization.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `Core.swift` JSON/helper layer (`JObj`, `dictv/arrv/vec2/padding`, `DGColor`, `parseColor`), `Res` resource/JSON cache and `FontBook` into UE classes (`FDGRes`/`UDGAssetCatalog`, `FDGFontBook`) with UE JSON (`FJsonSerializer`), `FVector2D`/`FLinearColor`/`FSlateFontInfo` and loose `Resources/{data,text,wb}` plus Mac-side `Resources/{img,fonts,bar,frames}` path lookup. Preserve relative paths, cache keys, fallback order and missing-file behavior.
- Translate `GameData.swift` (`DrinkDef`, `CardDef`, `LevelRow`, `RoundInfo`, `FamSkillWeight`, `AdvanceInfo`, `BGMBand`, `LevelInfo`, `RuleDef`, `TransformRule`, `DeckPattern`, `HandCard`, `GameData`) into typed UE loaders that read `Resources/data/Game/Gameplay/MainGame/*.json`; preserve every JSON key/struct field and expose typed getters for Rules/MatchUI.
- Translate `Localization.swift` (`TextDB`) into `FDGTextDB`: load all 17 `Resources/text/*.json` tables, preserve language selection (`SetLanguage`/persisted language), `text(table:key:)` lookup/fallback semantics, exact table names and keys, and 1.2 zh-Hant strings. Document how UE localization (FText/string tables) integrates without changing keys.
- Keep all public helper names/behavior callable from later UE files (`WBView`, `Flow`, `Rules`, `MatchUI`); document the exported API surface in the report.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- `Resources/text` (17 tables) vs `context/v12-delta-evidence.md` (Text 17/17 identical to original 1.2 pack) and every key used by `Localization.swift`.
- `Resources/data/Game/Gameplay/MainGame/*` vs `GameData.swift` field-by-field; count files/keys with Python and record the original key names for every struct.
- `context/v12-inventory.md` + `context/v12-delta-evidence.md` (262/261 Game files, 1.2 zh-Hant strings) + `context/v12-settings-ui-notes.md` for labels. Record every Swift-vs-original discrepancy and fix in UE.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE01_CORE_DATA_LOCALIZATION.md` early and often in `C:\agent-kit\UE01_CORE_DATA_LOCALIZATION.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
