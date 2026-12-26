# Task UE08 — UE rewrite 08: game flow, overlays, transitions, hooks

- **Unit:** UE08 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-8. **Report file:** `UE08_GAME_FLOW.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/Flow.swift` (1713 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGFlow.h`, `DGFlow.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `Flow.swift` (`sysT/uiT/evT/helpT`, `storySplit`, debug env checks `dgFast`/`dgForcedResult`, `DialogueRunner`, `StageVC`, `MenuGlyphView`, suspend/resume extension) into `FDGFlow` / `UDGFlowController` UE screen router & overlay stack.
- Preserve every flow route/transition, overlay ordering, dialogue runner behavior, match/bar/search/event/meta/settings entry points, hook propagation, timers and debug hooks. Map `DG_*` env vars to UE console variables/command-line switches with identical names/semantics.
- Provide a clean integration API for FrontEnd, MatchUI, Search, Bar, EventScene, SettingsUI; document every method the other agents call.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- `context/v12-unit-plan.md`, `context/status.md`, `context/v12-inventory.md`, `context/v12-delta-evidence.md`; original screen graph from `Resources/wb` and script hooks from `Resources/data/Scripts.json`.
- List every route, overlay and debug hook in a table (Swift file:line ↔ UE file:line ↔ original evidence/behavior). Fix any Swift discrepancy vs original evidence and disclose.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE08_GAME_FLOW.md` early and often in `C:\agent-kit\UE08_GAME_FLOW.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
