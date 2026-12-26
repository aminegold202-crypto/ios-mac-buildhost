# Task UE11 — UE rewrite 11: match card model and choice/film/coin-flip UI

- **Unit:** UE11 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-11. **Report file:** `UE11_MATCH_CARDS_FLOWUI.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/MatchCards.swift` (641 lines), `Sources/MatchFlowUI.swift` (525 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGMatchCards.h`, `DGMatchCards.cpp`, `DGMatchFlowUI.h`, `DGMatchFlowUI.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `MatchCards.swift` (`MatchCardVM`, `MatchHandController`) into `FDGMatchCards` Slate/UMG classes: card VM fields/derived states (icon/rank/usable/deny/focus), hand fan/layout/paging/select/use/return callbacks and animations.
- Translate `MatchFlowUI.swift` (`MatchChoiceController`, `MatchFilmController`, `MatchCoinFlipController`) into `FDGMatchFlowUI`: WB_Choise choice panel, film/flip animations, coin flip/result widgets using UE timers/Slate instead of UIKit animations.
- Preserve widget IDs, text keys, timing constants, callbacks and integration API expected by MatchUI (agents 13/14).
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- Original card/trick/fam tables under `Resources/data/Game/Gameplay/MainGame/*` and `Resources/wb/{WB_MainGame_SkillCard,WB_MainGame_BeforeStart_V2,WB_Choise,WB_CoinFlip,WB_CoinFlipResult,WB_PlayerAnimation}.json`; `Resources/text/{Battle,Trick,UI}.json`.
- `context/v12-inventory.md` (DGMatchUI widget map/card semantics) + `context/status.md`; verify every card attribute/usable rule/widget rect/text key and record mismatches fixed.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE11_MATCH_CARDS_FLOWUI.md` early and often in `C:\agent-kit\UE11_MATCH_CARDS_FLOWUI.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
