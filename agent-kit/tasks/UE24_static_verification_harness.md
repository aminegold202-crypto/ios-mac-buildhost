# Task UE24 — UE rewrite 24: static verification harness for all UE rewrite units

- **Unit:** UE24 (18-agent UE rewrite wave, model `#max`; 25 UE tasks across 18 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-17 (primary task). **Report file:** `UE24_STATIC_VERIFICATION_HARNESS.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#max`.
- **Assigned reference sources (read-only):** `tasks/UE01_*.md`…`tasks/UE25_*.md`, `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, all files under `Sources/`, `Resources/data/`, `Resources/text/`, `Resources/wb/`, `reference/bar-json/`, `context/v12-delta-evidence.md`, `context/evidence-ledger.md`.
- **UE target files (create/edit ONLY these):** `ue/Tools/verify_ue_rewrite.py` (new), `ue/Tools/README.md` (new), `ue/STATIC_VERIFICATION_CONTRACT.md` (new), and the workspace-root report `UE24_STATIC_VERIFICATION_HARNESS.md`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and all task files `tasks/UE01_*.md`…`tasks/UE25_*.md` to derive expected target files and report names.

## Mission

Build the reusable static verification harness for the entire UE 5.8 rewrite (UE01–UE25) so the main agent and Mac build runs can validate every agent's output before/after merging. The script must derive the contract from the task files rather than hardcoding a guess, work with Python 3 standard library only on Windows and macOS, support a clean pass/fail/JSON output for CI, and validate its own checker with fixtures. This is real tooling, not a report-only audit. Other agents are writing UE files concurrently on other machines, so the live Windows workspace may only contain the skeleton during your run: use the harness's baseline/dry-run mode and disclose which files are expected-pending rather than failing the task because the rewrite is not merged yet. Windows RDP has no Xcode/UE engine: compile/UBT/simulator checks stay `PENDING MAC` / `PENDING UE BUILD`.

## Required work

- Implement `ue/Tools/verify_ue_rewrite.py` with Python 3 stdlib (`argparse`, `json`, `re`, `pathlib`, `hashlib`, `tempfile`), deterministic output and clear exit codes:
  - Parse every `tasks/UE*.md` (UE01–UE25) to extract unit ID, report filename (`Report file: \`NAME.md\``), expected UE target files from the `UE target files` line (including paths under `ue/` or `ue/Source/DrunkenGoddessUE/`), and required report path in workspace root. Skip/handle non-code target files appropriately (e.g. `ue/Tools/*.py`, `ue/Resources/*`, config files) with per-file checks.
  - For every expected C++/UE file (`*.h`, `*.cpp`, `*.cs`, `*.ini`, `*.uproject`): check existence, non-empty size, line count, UTF-8 readability; for headers/sources check `#pragma once` (headers), `CoreMinimal.h` include first/early for UE headers/sources where required, and report size/line statistics.
  - Scan all UE module text files under `ue/Source/DrunkenGoddessUE/` and allowed `ue/Config`, `ue/Source/*.cs`, `ue/*.uproject` for forbidden native leftovers and contract violations: Swift/UIKit/Foundation tokens (`import UIKit`, `import Foundation`, `UIView`, `UIColor`, `UIImage`, `UIViewController`, `CGRect`, `CGPoint`, `CGSize`, `AVAudioPlayer`, `MTKView`, `ProcessInfo`, `Bundle.main`) and any reference to `reference/reflux-player`/`reflux-player`. Use token-aware matching (word boundaries, allow explanatory comments? define and document exact rules; avoid false positives inside identifier names like `FDG...`). Provide a clear allowlist mechanism with documented use only for string mentions in comments that are legitimate disclosures? Prefer zero occurrences in code files and document comment stripping behavior.
  - Verify reports exist and contain required headings (e.g. `Status`, file/coverage mapping, original-game comparison, static checks, `PENDING` markers) for units marked complete; map report names from task files. In baseline mode, list missing reports/files as `PENDING`.
  - Validate original data counts when `Resources/` and `reference/bar-json/` exist: data=266 (261 under Game), text=17, wb=99, bar-json=5; parse JSON validity counts; compare against `ue/Resources/GAME_DATA_MANIFEST.json` if present (optional).
  - Modes: default human-readable report; `--json <path>` machine-readable result; `--strict` (exit non-zero on any missing expected file/report/token violation; used after merges); `--baseline` (report missing files as pending, only fail on forbidden token violations in present files, with summary counts); `--self-test` (build temporary fixture task file + synthetic UE files in a temp dir, assert the checker passes clean fixtures and catches missing file, forbidden token, missing heading; exit non-zero if self-test fails). Never write into the repository during verification except when `--json` path is requested.
- Write `ue/Tools/README.md` documenting usage (Windows PowerShell and macOS/Linux commands), exit codes, JSON schema, how to add new tasks, and the limitation that this is static verification only (no compile/UBT).
- Write `ue/STATIC_VERIFICATION_CONTRACT.md` listing the derived expected file/report matrix for UE01–UE25 (unit, report, target files, check class) and what the harness checks/does not check.
- Run on Windows from `C:\agent-kit`: `--self-test` must pass; `--baseline --json %TEMP%\...` on the current workspace must run cleanly and show current expected-pending files (since agents are still working) plus zero forbidden-token violations in present skeleton files. Record exact commands/results and counts in the report. Do not claim other units passed; state the baseline status.

## Original-game comparison (mandatory)

Compare against the original game evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- `ue/ORIGINAL_GAME_REFERENCE.md`, `context/v12-delta-evidence.md`, `context/evidence-ledger.md` — the static data-count checks (266/17/99/5) must cite evidence and record actual counts in the report.
- Record a comparison table in the report: `contract/evidence | verification rule | actual baseline result | match / pending / disclosure`.

## Static verification & deliverables

- Write/update `UE24_STATIC_VERIFICATION_HARNESS.md` early and often in `C:\agent-kit\UE24_STATIC_VERIFICATION_HARNESS.md`; finish with a concise summary message. Required report sections: status; harness coverage/CLI; original-game comparison table; static checks (exact commands/results including `--self-test` and baseline); PENDING UE BUILD/PENDING MAC/UNKNOWN; integration assumptions/limitations.
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, `Sources/**`, original `Resources/**`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
