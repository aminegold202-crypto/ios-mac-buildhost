# Task UE23 — UE rewrite 23: DG_* debug hooks, console variables and self-test registry

- **Unit:** UE23 (18-agent UE rewrite wave, model `#max`; 25 UE tasks across 18 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-16 (primary task). **Report file:** `UE23_DEBUG_HOOKS_SELFTEST.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#max`.
- **Assigned Swift sources (read-only):** all 49 files under `Sources/` for debug/tuning hook usage, with primary references `Sources/Flow.swift`, `Sources/MatchUI.swift`, `Sources/EventScene.swift`, `Sources/ScriptRuntime.swift`, `Sources/BarView.swift`, `Sources/BarRenderer.swift`, `Sources/Rules.swift`, `Sources/Settings.swift`, `Sources/WBView.swift`, `Sources/EndingScene.swift`, `Sources/MatchFlowUI.swift`, `Sources/AudioEngine.swift`.
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGDebug.h`, `DGDebug.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, `context/v12-unit-plan.md`, `context/status.md`, and every assigned Swift source.

## Mission

Port the native debug and tuning hook layer to self-contained Unreal Engine 5.8 C++ so every `DG_*` environment switch/override used by the native port has a canonical UE console-variable/environment equivalent with the same name, type, default and semantics, and so the `v12_rules_selftest` / `v12_settings_selftest` entry points have a UE self-test registry to plug into. This is real UE C++ (new `FDGDebug` / self-test registry classes), not a report-only audit. Do not edit other agents' files; document integration points as `PENDING INTEGRATION` where another module must call the registry. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator checks `PENDING MAC` / `PENDING UE BUILD`.

## Required work

- Enumerate every `DG_*` process-environment hook across all 49 `Sources/*.swift` files (at minimum the 28 hooks found in the current tree: `DG_AUDIO_DIR`, `DG_AUTO`, `DG_BARMODE`, `DG_BAROFF`, `DG_DBG_RESULT`, `DG_DIFFICULTY`, `DG_EVENT`, `DG_EVENT_AUTO`, `DG_EVENT_TRACE`, `DG_HIDE`, `DG_HOLD_MID`, `DG_HOLD_PUT`, `DG_HOLD_RESULT`, `DG_INSTANT`, `DG_LEVEL`, `DG_NOAUTO`, `DG_NOGUIDE`, `DG_NOPERSIST`, `DG_PICK`, `DG_PICK_DELAY`, `DG_RESET_PROGRESS`, `DG_RESULT`, `DG_SCREEN`, `DG_SEARCHNOCTRL`, `DG_STEP`, `DG_V12SELFTEST`, `DG_V12SETTEST`, `DG_WBDEBUG`). For each record exact Swift file:line, value type/parsing (`!= nil` bool, `Int`, `Double`, comma-split string, directory path), default when unset, and the subsystem that consumes it.
- Implement `FDGDebug` in `DGDebug.h/.cpp` using UE 5.8 APIs (`IConsoleManager`, `FPlatformMisc::GetEnvironmentVariable`, `FParse::Value`/`FCommandLine`, `FString`, `TArray`, `TMap`, `UE_LOG`):
  - Typed accessors `GetBool/GetInt/GetDouble/GetString/GetStringList` preserving the Swift semantics (presence-only bool vs numeric parse fallbacks, e.g. `DG_PICK_DELAY` default 0.7, `DG_HOLD_*` unset = no hold, `DG_RESULT` fallback 0, `DG_STEP` default 0, `DG_EVENT` default `CS_EVENT_010_00`).
  - Registration of matching `DG_*` console variables (or command-line/environment lookup fallback) with exact names and documented types/defaults; support `DG_*` env variables first for parity and console variable overrides for runtime tuning. Do not rename any hook.
  - A static descriptor table/catalog with each hook name, type, default, source file:line, consumer subsystem, and a dump helper (`DumpHooks()`) logging the active values (useful for Mac smoke runs).
  - A self-test registry `FDGDebugSelfTestRegistry` (register `{name, TFunction<void()>}`; execute by name or all; record pass/fail/log output). Provide registration points and documented expectations for the two native self-test names `v12_rules_selftest` and `v12_settings_selftest` (do not fabricate their results; their ported assertions live in the Rules/Settings tasks and must register here later — mark `PENDING INTEGRATION`).
  - Keep types/strings/identifiers UE-native, `#pragma once`, `CoreMinimal.h` first, no Swift/Foundation/UIKit APIs, no globals with static initialization-order hazards beyond function-local statics or UE idioms.
- Document the exact wiring other tasks need (e.g. `FDGDebug::GetBool(TEXT("DG_INSTANT"))`, `GetDouble`, self-test registration) in the report; do not edit other files.
- Run static checks from `C:\agent-kit`: list all `DG_*` hooks in Swift vs `DGDebug.*` (name/count parity), verify every hook literal appears in UE code, grep for forbidden UIKit/Swift/Foundation tokens, header guard/include order, and compile-sanity checks (no obvious undefined types/includes) via Python/grep. Record exact results.

## Original-game comparison (mandatory)

Compare against the original game evidence and native contract (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- Swift hook lines vs `DGDebug.*`; `context/v12-unit-plan.md` (verified rules/settings self-test counts 13/13 and 34/34 evidence) and `context/status.md`; original data values only where a hook's default/constant is data-driven (e.g. event ID, level bounds) and cite the JSON key.
- Record a comparison table in the report: `Swift file:line | UE file:line | original/context evidence (file + key/value) | match / fixed / disclosure`. Debug hooks themselves are port-only; preserve names/semantics and mark original parity `N/A (debug hook)` where applicable, never invent original game hooks.

## Static verification & deliverables

- Write/update `UE23_DEBUG_HOOKS_SELFTEST.md` early and often in `C:\agent-kit\UE23_DEBUG_HOOKS_SELFTEST.md`; finish with a concise summary message. Required report sections: status; Swift→UE coverage table for all hooks; original-game comparison table; static checks (exact commands/results); PENDING UE BUILD/PENDING MAC/PENDING INTEGRATION/UNKNOWN; integration assumptions.
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, `Sources/**`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
