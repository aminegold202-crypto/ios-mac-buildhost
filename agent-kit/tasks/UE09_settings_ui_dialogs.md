# Task UE09 — UE rewrite 09: settings UI, choice, help, tips, toast dialogs

- **Unit:** UE09 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-9. **Report file:** `UE09_SETTINGS_UI_DIALOGS.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/SettingsUI.swift` (675 lines), `Sources/HelpUI.swift` (161 lines), `Sources/TipsUI.swift` (277 lines), `Sources/ToastUI.swift` (93 lines), `Sources/ChoiceUI.swift` (129 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGSettingsUI.h`, `DGSettingsUI.cpp`, `DGChoiceUI.h`, `DGChoiceUI.cpp`, `DGHelpUI.h`, `DGHelpUI.cpp`, `DGTipsUI.h`, `DGTipsUI.cpp`, `DGToastUI.h`, `DGToastUI.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `SettingsUI.swift` (`SettingsController` + `StageVC` extension) into `FDGSettingsUI`: WB_Setting Basic/Sound/Language tabs, every option/volume row, Defaults/Decide/Back, dirty confirm (`WB_Setting_Confirm`), option list/grid, language grid, labels/values, apply/persist through `UDGSettings`.
- Translate `ChoiceUI.swift` (`G06ChoiceSimpleController`) into `FDGChoiceUI`: title/challenge choice dialog (`WB_ChoiseSimple`) wiring and callbacks.
- Translate `HelpUI.swift` (`g06HelpPages`, `g06HelpKey`, `g06ActiveRule`, `g06SoulCards`, `g06SoulHelp`, `G06SoulTrickHelpController`) into `FDGHelpUI`.
- Translate `TipsUI.swift` (`g06TipKeys`, `g06TipTable`, `g06TipPages`, `g06TipHas`, `G06TutorialController`, `G06TipsController`) into `FDGTipsUI`.
- Translate `ToastUI.swift` (`G06AutoSaveToastController`, dismiss) into `FDGToastUI`.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- `context/v12-settings-ui-notes.md` + `context/v12-inventory.md` (all EDGSet rows/options/labels/defaults, 1.0.1 rows) vs `SettingsUI.swift` row-by-row.
- `Resources/wb/{WB_Setting,WB_Setting_Confirm,WB_Setting_ChoiceButton,WB_Setting_ChoiceButtonLang,WB_Setting_OptionList,WB_Setting_OptionRow,WB_Setting_TabButton,WB_Setting_VolumeRow,WB_ChoiseSimple,WB_ChoiseSimpleButton,WB_Guide_Button,WB_TipsList,WB_TipsList_Entry,WB_TutorialDialog,WB_TutorialDialogButton,WB_AutoSaveToast,WB_MainGame_FamTrickHelpDialog,WB_SoulTrickHelpDialog,WB_TrickList_RankPanel}.json`; `Resources/text/{Help,UI,System,SoulsSkill,Trick,Battle}.json`; verify each label/value/option/help page key and layout.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE09_SETTINGS_UI_DIALOGS.md` early and often in `C:\agent-kit\UE09_SETTINGS_UI_DIALOGS.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
