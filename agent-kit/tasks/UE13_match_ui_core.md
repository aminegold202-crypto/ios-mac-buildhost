# Task UE13 — UE rewrite 13: match UI core loop A (MatchUI.swift 1-1754)

- **Unit:** UE13 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-13. **Report file:** `UE13_MATCH_UI_CORE.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/MatchUI.swift` (3480 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGMatchUI_Core.h`, `DGMatchUI_Core.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate ONLY `MatchUI.swift` lines 1–1754 into `DGMatchUI_Core.h/.cpp`: `TouchCatcher` (→ touch adapter), match text helpers (`matchRuleName`, `matchRuleBody`, `matchFormat`, `matchStageSize`), `MatchGrowthBox`, and `BattleView` core: init/state, scheduling `after`, platform suspend/resume, scene setup, BGM, match start, HUD (`setHud`, `hudNumbers`), menus/StatusCheck/GameMenu, bottles deal/tray/bonus, choice loop, Shuffle, camera views/rigs, film/frame, cards loop/UseCard. Lines 1755–3480 belong to agent-14 — do not convert them; provide shared types/accessors in `DGMatchUI_Core.h` that `DGMatchUI_Flow` can include.
- Preserve the state machine, stage 1920×1080 layout, timers, random/deterministic behavior, touch handling and callbacks; replace UIKit with UE Slate/UMG + timers, and use `UDGRules` (agent-4) / `UDGSettings` / `FDGTextDB` / `FDGMatchWorld` / `FDGMatchCards` interfaces (document exact assumptions).
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- Original `Resources/wb` widgets (WB_MainGame, WB_MainGame_BeforeStart_V2, WB_MainGame_SkillCard, WB_Choise, WB_CoinFlip*, WB_MainGame_DrinkDeckBonus, WB_MainGame_RountTurnCount, WB_MainGame_CurrentFamRule, WB_GameMenu*, WB_Coin, ...), `Resources/text/{Battle,Trick,FamRule,UI}.json`, original `Resources/data/Game/Gameplay/MainGame/*`.
- `context/v12-inventory.md` DGMatchUI widget map, `context/evidence-ledger.md`, `context/status.md`; compare card/bottle/tray/section state transitions and all UI rects/keys; list discrepancies fixed and cross-file interface assumptions.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE13_MATCH_UI_CORE.md` early and often in `C:\agent-kit\UE13_MATCH_UI_CORE.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
