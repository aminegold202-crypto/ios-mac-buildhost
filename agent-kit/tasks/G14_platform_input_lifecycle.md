# Task G14 — Platform / input / lifecycle integration + device-readiness fidelity (overall-faithful package)

- **Unit:** G14 (overall-fidelity package; NOT part of the v1.2 20-unit / F-series ledger; never count in task4 X/20)
- **Agent role:** coding agent on Windows RDP (`C:\agent-kit`, no Xcode/simulator/device)
- **Report file:** `G14_PLATFORM_INPUT_LIFECYCLE.md` (workspace root)
- **Ownership:** You own G14 only. Do NOT touch task*.txt, fuction.txt, overall.txt, set-progress.sh, queue/current-task files; do not assign/queue units. Stay out of G02/G03 search scene/rules, G08 3D renderer, G06 save serialization, G10 text system; integrate through existing entry points/hooks.

## Goal
Close platform/device integration gaps so the port behaves like the original app on iPhone/iPad: original touch/gesture mapping and multi-touch, aspect-ratio/safe-area scaling, orientation/lifecycle handling (background/foreground pause-resume, audio session interruptions), startup/relaunch behavior, memory/performance safeguards, and device-only dependencies (Info.plist capabilities, bundle metadata, OS version guards).

## Reference material (workspace)
- Reference: `reference/reflux-player/Player/Source/DrunkenGoddess/DGTouch.cpp/.h`, `DGMatchUI.cpp/.h`, `DGMatch.cpp/.h`, `DGUI.cpp/.h`, `DGScreen.cpp/.h`, `DGSave*`/persistence files if present, `DGAssets.cpp/.h`.
- Data: `Resources/data/Game/Gameplay/Search/**` (`Data_PlayerSearch.json`, input mappings), `Seq.json`, `Resources/wb/WB_InteractInputButton.json`, `WB_Guide_Button.json`, `WB_MainGame_SelectGlassGuide.json`, `WB_MainGame_*.json` input areas, `Resources/data/Game/Gameplay/MainGame/**`; `reference/resources-manifest.txt`.
- Current port: `Sources/Core.swift`, `main.swift`, `DGControl.swift`, `Flow.swift`, `Settings.swift`, `SettingsUI.swift`, `Widgets.swift`, `WBView.swift`, `MatchUI.swift`, `BarView.swift`, `Search*` (existing touch hooks only), `Info.plist`, `build.sh`, `package.sh`.
- Disclosures: `context/status.md`, `context/evidence-ledger.md`, `context/v12-*`, F-series reports present in workspace.

## Method
1. Produce an evidence matrix: original input/touch/lifecycle rule (`file:line`), current Swift implementation (`file:line`), status, concrete gaps. Cover touch routing/priority, drag/click thresholds, multi-touch, edge gestures, input mapping for match/bar/search, orientation, safe areas, scaling (design resolution mapping), pause on background/interruption, resume, audio session category/interruption hooks, lifecycle save hooks (call G06 APIs if present), Info.plist keys/orientation, minimum iOS target and guarded APIs.
2. Implement evidenced fixes additively (e.g. `Sources/PlatformLifecycle.swift`, `Sources/InputRouter.swift` plus minimal hooks in `Core.swift`/`main.swift`/`DGControl.swift`). Keep changes build-safe under iOS 16 target and avoid touching rule logic; expose clean hooks for other packages.
3. Audit `Info.plist`/`build.sh`/`package.sh` device-readiness (supported orientations, status bar, launch screen, bundle metadata, linked frameworks) against reference and disclose anything needing Mac/device validation.
4. Existing `DG_*` debug hooks must keep working. Never fabricate simulator/device results. Static checks on Windows only (Swift delimiter/syntax review, plist/property-list validation via Python `plistlib`, grep proofs). Mark `xcrun swiftc -parse`, simulator build, device build/install as **PENDING MAC/DEVICE**.

## Deliverables
- New source files/edits + `G14_PLATFORM_INPUT_LIFECYCLE.md` updated early/often: evidence matrix, files changed (`file:line`), static checks, PENDING MAC/DEVICE test checklist (background/foreground, interruption, multi-touch, rotation/aspect, relaunch), PENDING ASSET/unknowns.
- Finish with a concise summary.
