# Task UE07 — UE rewrite 07: front-end boot/title/difficulty screens

- **Unit:** UE07 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-7. **Report file:** `UE07_FRONTEND_SCREENS.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/FrontEnd.swift` (1202 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGFrontEnd.h`, `DGFrontEnd.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `FrontEnd.swift` (`FrontEndAudio`, `TitleDialogue`, `TutorialDialogController`, `DifficultyController`, `StageVC` extension: boot, language select, title screen, difficulty select, title line, exit) into UE screen/controller classes driven by `DGFlow`.
- Preserve layout/screen selection from `Resources/wb`, title dialogue typing/timings, audio cues, tutorial pages, language selection persistence, difficulty labels/help/confirm flow and challenge entry hooks.
- Keep all text keys/dynamic format arguments exact and route settings/save/progression through the UE services (`UDGSettings`, `FDGProgression`, `FDGTextDB`). Document flow API assumptions.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- `Resources/text/*.json` (17 tables; no `Title` table — use the keys actually referenced by `FrontEnd.swift`, in `UI/System/Help/Event/DEMO/...`); `Resources/wb/{WB_Boot,WB_Title,WB_Title_Logo,WB_LanguageSelect,WB_TutorialDialog,WB_TutorialDialogButton,WB_DifficultySelect,WB_DifficultyCard,WB_ChoiseSimple,WB_Coin,WB_Common_Frame,WB_Credits}.json`; `context/v12-inventory.md`, `context/v12-delta-evidence.md` (1.2 zh-Hant lines), `context/status.md`.
- Original difficulty/level data under `Resources/data/Game/Gameplay/MainGame/*`; verify labels/values. Record every screen/text key and any discrepancy fixed.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE07_FRONTEND_SCREENS.md` early and often in `C:\agent-kit\UE07_FRONTEND_SCREENS.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
