# Task H01 — G04 event-script runtime: full-script / opcode coverage audit (follow-up)

- **Unit:** H01 (overall-fidelity follow-up; NOT a G package, NOT part of v1.2 20-unit / F ledger; never count in task4 X/20)
- **Owner:** agent-1 (G04 owner). **Report file:** `H01_G04_SCRIPT_COVERAGE.md` (workspace root)
- **Canonical base:** main `ccb606a` — G01–G14 merged EXCEPT G03 (agent-13 owns G03: do NOT create/edit `SearchRules/SearchSceneProtocol/SearchScript/SearchMode/SearchUI`). Your workspace Sources were refreshed to `ccb606a`; ignore any older snapshot in old reports.

## Scope (edit only these files)
`Sources/ScriptParser.swift`, `Sources/ScriptRuntime.swift`, `Sources/EventScene.swift`.
Read-only: `Flow.swift`, `MatchUI.swift`, `Rules.swift`, `reference/reflux-player/**`, `Resources/data/Scripts.json` (if present). If a fix is needed outside scope, describe the exact patch in the report instead of applying it.

## Goals
1. **Script inventory:** list every event script ID reachable from the shipped flow (opening, post-match `CS_EVENT_030`…`CS_EVENT_230`, challenge, `CS_Battle_GameOver`/endings, staff roll, draw/rematch, plus any `CS_Search_*` scripts — read-only; G03 owns search). Cite `file:line` for each caller and count occurrences in `Resources/data/Scripts.json` when the file is available in your workspace.
2. **Opcode coverage matrix:** parse each reachable script's commands and compare with `ScriptRuntime` dispatch (and C++ reference `DGScript.cpp` / `DGLua.cpp`). List every command name that is unhandled or only partially handled, with script/count and evidence (`file:line` in C++ reference).
3. **Implement missing evidenced handlers** in scope files where behavior is clear from reference/data; never invent payload values, texts, or assets — log `PENDING ASSET`/`PENDING MAIN` honestly.
4. **Static post-match trace:** verify `MatchUI` → `Flow.onEventFinished` → `EventScene` wiring for win/lose/draw/challenge/ending and choices; list any missing hookup in the report (exact file:line + suggested minimal patch).

## Rules / verification
- Work only in `C:\agent-kit`; never touch `.agent/queue.json`, `.agent/current-task.json`, task-progress files (`task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`); no GitHub repos/push/uploads; no secrets.
- Windows has no Swift/Xcode: do careful static checks (delimiter/identifier scan with Python, API signature read). Mark all compile/simulator checks **PENDING MAC**.
- Minimal evidence-backed edits only; keep existing style. Write the report early/often with: inventory table, opcode matrix, changes (`file:line` + why), static checks, PENDING MAC checklist, residual gaps. Finish with a concise summary.
