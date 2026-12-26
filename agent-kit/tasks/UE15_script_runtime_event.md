# Task UE15 — UE rewrite 15: script parser/runtime and event scene

- **Unit:** UE15 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-2 (queued second task after primary UE02). **Report file:** `UE15_SCRIPT_RUNTIME_EVENT.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/ScriptParser.swift` (195 lines), `Sources/ScriptRuntime.swift` (552 lines), `Sources/EventScene.swift` (922 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGScriptParser.h`, `DGScriptParser.cpp`, `DGScriptRuntime.h`, `DGScriptRuntime.cpp`, `DGEventScene.h`, `DGEventScene.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `ScriptParser.swift` (`ScriptPickArm`, `ScriptCmd`, `ScriptLib`) into `FDGScriptParser` parsing every program/opcode/arg in original `Resources/data/Scripts.json` with the same data model and semantics.
- Translate `ScriptRuntime.swift` (`ScriptVal`, `ScriptArgs`, `ScriptFrame`, `ScriptHost`, `ScriptRuntime`) into `FDGScriptRuntime`: stack/frames, conditions, pick arms, `do`/Dialogue, goto, waits, variable/flag ops and host callbacks; UE timers/async instead of Swift closures.
- Translate `EventScene.swift` (`EventScene`) into `FDGEventScene`: script-host scene/renderer/touch/dialogue integration for event scripts.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- Original `Resources/data/Scripts.json`: use Python to count programs/opcodes/args and compare with parser coverage; list opcode histogram and any unhandled opcode explicitly.
- `Resources/data/Game/EventScript/Event/*`, `Resources/data/Game/EventScript/StaffRoll/*`, `Resources/data/Seq.json`, `context/v12-inventory.md`, `context/status.md`; verify event script behavior and ids.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE15_SCRIPT_RUNTIME_EVENT.md` early and often in `C:\agent-kit\UE15_SCRIPT_RUNTIME_EVENT.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
