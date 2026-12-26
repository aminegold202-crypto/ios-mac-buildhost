# Task UE26 — UE rewrite 26: independent cross-module integration review and API contract audit

- **Unit:** UE26 (20-agent UE rewrite wave, model `#max`; 27 UE tasks across 20 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-19 (primary task). **Report file:** `UE26_INTEGRATION_REVIEW.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#max`.
- **Assigned reference sources (read-only):** all task specs `tasks/UE01_*.md`…`tasks/UE27_*.md`, all 49 files under `Sources/` (Swift reference), `ue/Source/DrunkenGoddessUE/*` (current skeleton and any UE files present in the workspace), `ue/Source/*.cs`, `ue/Config/*.ini`, `ue/DrunkenGoddessUE.uproject`, `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, `Info.plist`, `build.sh`, `package.sh`, `context/*.md` evidence.
- **UE target files (create/edit ONLY these):** `ue/Tools/audit_integration.py` (new) and the workspace-root report `UE26_INTEGRATION_REVIEW.md`. Do NOT edit any other agent's UE source, task file, report, `Sources/**`, `Resources/**`, `reference/**`, or memory/progress files.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, all task files `tasks/UE01_*.md`…`tasks/UE27_*.md`, the baseline UE skeleton files, and `Info.plist`/`build.sh`/`package.sh`.

## Mission

Act as the independent reviewer for the UE 5.8 C++ rewrite. On this isolated Windows RDP workspace you only see the baseline skeleton plus your own files — other agents are still writing their modules on other machines and will be merged later. Your job is therefore to (a) build a real, runnable cross-module integration audit tool that works on any merged workspace tree, (b) audit the task contracts UE01–UE27 for cross-module conflicts/omissions/contradictions before merge, and (c) line-review the baseline UE skeleton files against the native Swift/bootstrap evidence and report prioritized, actionable findings. This is a real review/tooling unit, not a report-only audit and not a rewrite of other agents' files. Mark everything that depends on code not yet merged as `PENDING MERGE`; compile/run checks are `PENDING MAC` / `PENDING UE BUILD`.

## Required work

- Implement `ue/Tools/audit_integration.py` (Python 3 standard library only, deterministic, Windows + macOS):
  - `--baseline` (default when no `--root`): audit the current workspace per what is present; list missing task target files as `PENDING MERGE` instead of hard failures; still fail on forbidden tokens or broken present files.
  - `--root <dir>` (or default `.`): audit a merged workspace tree (`ue/` + `tasks/` + reports). Parse every `tasks/UE*.md` to derive unit, owner, report filename, and target file list (do not hardcode a guessed list; tolerate path prefixes like `ue/Source/DrunkenGoddessUE/foo.h` and comma/backtick styles).
  - Cross-module checks on the UE tree:
    - For every `.h`/`.cpp`/`.cs`/`.ini`/`.uproject` expected by any task: existence, non-empty size, UTF-8 readability; headers start with `#pragma once`; UE headers/sources include `CoreMinimal.h` first/early (where the task requires it; report exceptions with rule).
    - Forbidden native leftovers with token-aware matching (word boundaries, not substring hits inside `FDG...` identifiers): `import UIKit`, `import Foundation`, `UIView`, `UIColor`, `UIImage`, `UIViewController`, `CGRect`, `CGPoint`, `CGSize`, `AVAudioPlayer`, `MTKView`, `ProcessInfo`, `Bundle.main`; and any `reference/reflux-player` / `reflux-player` reference. Scan `ue/**/*.h/.cpp/.cs/.ini/.uproject` and reports' code blocks only where specified; document exact rules.
    - Heuristic duplicate-definition / collision scan across headers/sources: duplicate `class`/`struct`/`enum class` names, same-name global functions, duplicate `DG_*` hook literals/registrations (report as WARN when expected to be declarations vs definitions; do not misreport forward declarations).
    - Include-graph sanity: every local `#include "Foo.h"` resolves to a file produced by some task or is a known UE engine header; detect direct include cycles (WARN/P0 as appropriate).
    - PENDING/placeholder ledger: collect `PENDING INTEGRATION`, `PENDING MAC`, `PENDING UE BUILD`, `PENDING ASSET`, `TODO`, `FIXME`, `PLACEHOLDER` markers from UE code and task reports with file:line so they can be triaged after merge.
    - Report checks: for each task report declared complete in the merged workspace, verify report exists in workspace root and contains the required headings (`Status`, original-game comparison, static checks, `PENDING`); in baseline mode list missing reports as `PENDING MERGE`.
    - Cross-task contract consistency: compare task files for contradictory claims (same target file owned by two tasks, same report name used twice, expected asset/data path mismatch vs `ue/ORIGINAL_GAME_REFERENCE.md`: data 266 [261 Game], text 17, wb 99, bar-json 5) and report conflicts as P0/P1 with task IDs.
  - Modes: `--json <path>` machine-readable result; `--strict` exit non-zero on any missing expected file/report, forbidden token, or P0; default exits 0 in baseline unless forbidden token/P0 in present files; `--self-test` builds temp fixtures (clean synthetic workspace passes; missing file, forbidden token, duplicate class, `PENDING` flag detection each caught) and exits non-zero if any fixture fails. Print a concise summary with counts per category.
- Task-contract audit: derive and check the expected owners/reports/targets matrix for all 27 task specs, list each task's claimed integration points (`DGDebug`, `DGAssetRegistry`, staging paths, Build.cs modules, etc.), and record any gap or contradiction with task IDs and line references.
- Baseline skeleton review (evidence-backed): read every baseline file under `ue/Source/` and `ue/Config/`/`*.uproject`, compare against `Info.plist`, `build.sh`, `package.sh`, `Sources/*.swift` bootstrap/game-instance evidence, and `ue/README_UE_REWRITE.md`; report concrete mismatches or risks (P0/P1/P2) with `file:line` and evidence `file:line`.
- Run on Windows from `C:\agent-kit`: `python ue\Tools\audit_integration.py --self-test`, then `python ue\Tools\audit_integration.py --baseline --json %TEMP%\ue26_baseline.json`, capture exact commands/results and counts. State clearly that other agents' code is not in this workspace yet (`PENDING MERGE`) and do not claim those units passed review.

## Original-game comparison (mandatory)

Compare against the original game evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- `Info.plist`, `build.sh`, `package.sh`, `ue/ORIGINAL_GAME_REFERENCE.md`, `context/v12-delta-evidence.md`, `context/evidence-ledger.md`, `context/status.md`, and `Sources/*.swift` where bootstrap/game identity is defined.
- Record a comparison table in the report: `evidence file:line/key | baseline UE file:line | expected value | match / fixed / PENDING MERGE / disclosure`. Include data-count references 266/17/99/5.

## Static verification & deliverables

- Write/update `UE26_INTEGRATION_REVIEW.md` early and often in `C:\agent-kit\UE26_INTEGRATION_REVIEW.md`; finish with a concise summary message. Required report sections: status; prioritized findings table (severity P0/P1/P2, task owner, file:line, issue, recommended fix, status/evidence); contract audit matrix for UE01–UE27; tool CLI/modes; original-game comparison table; static checks (exact commands/results incl. `--self-test` and baseline audit); PENDING MERGE/PENDING MAC/PENDING UE BUILD/UNKNOWN; integration assumptions/limitations.
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, `Sources/**`, `Resources/**`, `reference/**`, or other agents' target/report files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
