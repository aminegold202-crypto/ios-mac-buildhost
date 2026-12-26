# Task UE14 — UE rewrite 14: match UI flow B (MatchUI.swift 1755-3480)

- **Unit:** UE14 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-10 (queued second task after primary UE10). **Report file:** `UE14_MATCH_UI_FLOW.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/MatchUI.swift` (3480 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGMatchUI_Flow.h`, `DGMatchUI_Flow.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate ONLY `MatchUI.swift` lines 1755–3480 into `DGMatchUI_Flow.h/.cpp`: hands (`WB_PlayerAnimation`), drink pick loop (`PickGlass`/TakeGlass), cheers/drink/result, Match end + Growth (`WB_GameOver*`, `WB_LevelUpOk`, retry/next/title), `DrawCards` (`WB_MainGame_DrawCard`), Femme's Deception (`WB_MainGame_SuggestFamRule`, `WB_Choise`, 1.0.1 View Hand), FamRule modal help/tutorial screens, LoadingPause (View Hand), PickGlass glass-hit/guide flow. Lines 1–1754 belong to agent-13.
- Include `DGMatchUI_Core.h` for shared `BattleView` state; do NOT redefine its types. Document every needed Core field/method and add integration notes in the report so main agent can merge UE13+UE14.
- Preserve exact formulas/timings/text keys and replace UIKit with UE Slate/UMG + timers, using `UDGRules`/`UDGSettings`/`FDGTextDB`/`FDGMatchWorld` interfaces.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- Original `Resources/wb` widgets (WB_PlayerAnimation, WB_MainGame_DrinkDeckBonus, WB_MainGame_DrinkResult, WB_GameOver, WB_GameOver_Gauge, WB_GameOver_StatusUp, WB_LevelUpOk, WB_MainGame_DrawCard, WB_MainGame_SuggestFamRule, WB_Choise, WB_CommonDialogue, WB_MainGame_FamTrickHelpDialog, WB_SoulTrickHelpDialog, WB_TutorialDialog, WB_MainGame_SelectGlassGuide, WB_MainGame_SelectSkillCard, ...), `Resources/text/{Battle,Trick,FamRule,Help,UI,SoulsSkill}.json`, original gameplay JSON under `Resources/data/Game/Gameplay/MainGame/**`.
- `context/v12-inventory.md`, `context/v12-delta-evidence.md`, `context/status.md` (verified FamRule/View Hand/result flows, cost 100 rule change, growth/XP/coins/lives math); compare formulas/tables with original data and list fixes/disclosures.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE14_MATCH_UI_FLOW.md` early and often in `C:\agent-kit\UE14_MATCH_UI_FLOW.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
