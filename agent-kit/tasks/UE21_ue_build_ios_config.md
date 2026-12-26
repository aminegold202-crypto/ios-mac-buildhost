# Task UE21 — UE rewrite 21: UE 5.8 project build, module and iOS packaging configuration

- **Unit:** UE21 (18-agent UE rewrite wave, model `#max`; 25 UE tasks across 18 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-14 (primary task). **Report file:** `UE21_UE_BUILD_IOS_CONFIG.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#max`.
- **Assigned reference sources (read-only):** `Info.plist`, `build.sh`, `package.sh`, `build_layout.py`, `ue/README.md`, `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, `context/v12-delta-evidence.md`, `context/v12-settings-ui-notes.md`, `context/status.md`.
- **UE target files (create/edit ONLY these, under `ue/`):** `ue/DrunkenGoddessUE.uproject`, `ue/Config/DefaultEngine.ini`, `ue/Config/DefaultGame.ini`, `ue/Config/DefaultInput.ini` (create only if needed), `ue/Source/DrunkenGoddessUE.Target.cs`, `ue/Source/DrunkenGoddessUEEditor.Target.cs`, `ue/Source/DrunkenGoddessUE/DrunkenGoddessUE.Build.cs`, `ue/Source/DrunkenGoddessUE/DrunkenGoddessUE.h`, `ue/Source/DrunkenGoddessUE/DrunkenGoddessUE.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, `Info.plist`, `build.sh`, `package.sh`, and the UE skeleton files listed above.

## Mission

Audit and complete the Unreal Engine 5.8 iOS project/build configuration for the rewrite so the ported `DrunkenGoddessUE` module and all UE01–UE25 subsystems can compile and package as the same iOS app as the native port (`com.pukey.drunkengoddessreflux`, display name `Drunken Goddess Reflux`, version 1.0.2 build 1, minimum iOS 16.0, iPhone + iPad landscape only). This is a real configuration rewrite, not a report-only audit. Windows RDP has no Xcode/UE engine: verify statically and mark UBT/Xcode/simulator/device checks `PENDING UE BUILD` / `PENDING MAC`.

## Required work

- Verify every app-identity value against `Info.plist`, `build.sh` and `package.sh`: bundle ID `com.pukey.drunkengoddessreflux`, executable/bundle names, display name, `CFBundleShortVersionString` 1.0.2, `CFBundleVersion` 1, `MinimumOSVersion` 16.0, `UIRequiresFullScreen`, hidden status bar + view-controller-based status bar appearance, landscape-left/right only for iPhone and iPad, launch screen, single-scene manifest, arm64 device output and unsigned-IPA packaging constraints. Map each to the UE 5.8 setting when the exact key is verified; if a UE key cannot be verified on Windows, mark it `UNKNOWN` rather than inventing it. Preserve the existing verified skeleton keys unless evidence requires a correction.
- Audit `DrunkenGoddessUE.Build.cs` module dependencies against `ue/README_UE_REWRITE.md`, all task specs `tasks/UE01_*.md`…`tasks/UE25_*.md`, and the includes these tasks require (`CoreMinimal`, Slate/UMG, Json/JsonUtilities, MediaAssets, RHI/RenderCore, InputCore, ApplicationCore, AudioMixer/etc.). Add missing UE 5.8 modules and keep the dependency list minimal and iOS-compatible; document every dependency with the subsystem that needs it.
- Verify target rules (`DrunkenGoddessUETarget`, `DrunkenGoddessUEEditor.Target`), `.uproject` JSON validity/modules/plugins/target platforms, and `DefaultEngine.ini`/`DefaultGame.ini` game instance/map/mode wiring (`/Script/DrunkenGoddessUE.DGGameMode`, `DGGameInstance`), renderer/iOS settings, project identity and no-invented-value rules. Keep the game template map configuration coherent with an empty project skeleton; do not add asset references that do not exist.
- Check the original-game context for any platform/renderer constraint that affects config (e.g. landscape-only, 60 fps/high-refresh, Metal, fullscreen, files from `context/evidence-ledger.md` and `context/v12-settings-ui-notes.md`) and record it in the comparison table.
- Run static checks from `C:\agent-kit`: JSON parse of `.uproject`, INI duplicate/key sanity with Python, Build.cs dependency cross-check against task files/includes, grep for placeholders/TODO/stale values, and confirm no writes outside `ue/` + your report.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- `Info.plist` / `build.sh` / `package.sh` (native app packaging evidence) and `context/v12-delta-evidence.md`, `context/status.md`, `context/evidence-ledger.md`.
- Record a comparison table in the report: `reference file:line/key | UE config file:line | value evidence | match / fixed / disclosure`. If a UE 5.8 setting cannot be confirmed on Windows, mark `UNKNOWN` / `PENDING UE BUILD`.

## Static verification & deliverables

- Write/update `UE21_UE_BUILD_IOS_CONFIG.md` early and often in `C:\agent-kit\UE21_UE_BUILD_IOS_CONFIG.md`; finish with a concise summary message. Required report sections: status; reference→UE config mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING UE BUILD/PENDING MAC/UNKNOWN; integration assumptions.
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, other agents' target files, or the native `Sources/**`; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
