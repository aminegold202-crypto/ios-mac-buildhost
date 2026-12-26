# Task UE10 — UE rewrite 10: item/soul/trick/reward/dialogue meta UI

- **Unit:** UE10 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-10. **Report file:** `UE10_META_UI_SCREENS.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/ItemRewardUI.swift` (149 lines), `Sources/RewardAcceptUI.swift` (68 lines), `Sources/SoulResultUI.swift` (236 lines), `Sources/TrickListUI.swift` (247 lines), `Sources/DialogueUI.swift` (206 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGItemRewardUI.h`, `DGItemRewardUI.cpp`, `DGRewardAcceptUI.h`, `DGRewardAcceptUI.cpp`, `DGSoulResultUI.h`, `DGSoulResultUI.cpp`, `DGTrickListUI.h`, `DGTrickListUI.cpp`, `DGDialogueUI.h`, `DGDialogueUI.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `ItemRewardUI.swift` (`G06ItemGetController`, key row/title/text/asset helpers, pick key item info) into `FDGItemRewardUI`.
- Translate `RewardAcceptUI.swift` (`G06RewardAcceptController`, WB_RewardAcceptDialogue) into `FDGRewardAcceptUI`.
- Translate `SoulResultUI.swift` (soul id/name/text/ghost names, `G06SeqAssets`, shown list, bonus totals, `G06SoulResultController`) into `FDGSoulResultUI`.
- Translate `TrickListUI.swift` (`G06TrickListController` — Drunken Deception list) into `FDGTrickListUI`.
- Translate `DialogueUI.swift` (`g06FrontDoorLineKey/Text`, `G06SharedDialogueController`, `G06SearchInfoController`) into `FDGDialogueUI`.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- `Resources/text/{Item,SoulsSkill,Trick,Help,Battle,UI,System}.json` keys; `Resources/wb/{WB_ItemGet,WB_RewardAcceptDialogue,WB_SoulResult,WB_CommonDialogue_ForSearch,WB_SearchMode}.json` layouts.
- Original item/soul/trick/sequence data in `Resources/data/{Seq.json,Scripts.json}` + `Resources/data/Game/Gameplay/**`; verify IDs, bit masks, souls bonuses/totals, row formulas and text keys; record mismatches fixed.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE10_META_UI_SCREENS.md` early and often in `C:\agent-kit\UE10_META_UI_SCREENS.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
