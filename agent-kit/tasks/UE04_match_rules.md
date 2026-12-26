# Task UE04 — UE rewrite 04: match rules v1.2 (Rules.swift)

- **Unit:** UE04 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-4. **Report file:** `UE04_MATCH_RULES.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/Rules.swift` (1559 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGRules.h`, `DGRules.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `Rules.swift` completely into `DGRules.h/.cpp`: enums `D`/`C`/`R`, `WHO_*`/`K_*`/`SP_*`/`RB_*`/`HAND_MAX`/`SOUL_*`, `DrinkT`/`drinks`, `CardT`/`cards`, `GlassT`, `HCardT`, `GameState`, deterministic RNG (`rng_seed/rng/rnd/frand`), all level/deck tables (`lv_xp`, `lv_xp_hard`, `lv_alc`, `lv_trick`, `lv_hand`, `lv_lp`, `fam_max`, `reroll_base`, `ch_max`) and every rule function (`setup_deck`, `round_start`, `start_hand`, lock-in/shuffle/glass/drink/FamRule/rule_ok/rule_weight*/rule_suggest/end/growth helpers).
- Include the v1.0.2 `DA_MainGameRule.HardModifiers`: `FamSkillsIgnoringFamAlcoholCondition: ["DA_FamSkillItem_0006"]` (Astaquila ignores alcohol condition under Strong/99 showdowns) and `FamSkillComboWeightMultipliers: [{SkillItem:"DA_FamSkillItem_0006", Multiplier:2}]` under Strong; keep normal-mode rules unchanged.
- Replace Swift globals (`G`, `mod_free`, RNG state) with an explicit UE service/state object (`FDGRulesState` or singleton) exposing equivalent fields/functions and deterministic reset/seed behavior. Keep debug flags/hooks equivalent.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- Original `Resources/data/Game/Gameplay/MainGame/DA_MainGameRule.json` and fam-skill/card/drink/level JSONs: compare every constant/row/array (`drinks`, `cards`, `lv_*`, `fam_max`, `reroll_base`, `ch_max`, rule IDs/names, costs/weights, HardModifiers) with Python counts and table dumps; record all counts and any Swift-vs-original mismatch fixed in UE.
- `context/v12-delta-evidence.md` (1.0.2 HardModifiers), `context/v12-inventory.md`, `context/status.md`, `context/evidence-ledger.md`; verify 16 settings/EDGSet interactions only as referenced.
- If a rule value is approximated in Swift vs original data, follow the original game and disclose the Swift discrepancy in the report.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE04_MATCH_RULES.md` early and often in `C:\agent-kit\UE04_MATCH_RULES.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
