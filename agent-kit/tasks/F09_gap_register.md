# Task F09 — Remaining stub / log-only / disclosure gap register (post-20 follow-up, audit only)

- **Unit:** F09 (post-20 follow-up; does NOT change the task4 20-unit ledger and is never counted in X/20)
- **Agent role:** agent-5
- **Report file:** `F09_GAP_REGISTER.md` (workspace root)
- **Workspace:** `C:\agent-kit` (Windows RDP)
- **Ownership:** You own `F09` only. Audit/read-only task: make **no source or resource edits**. Do not edit task/progress files, `set-progress.sh`, queue/current-task files. Do not assign/queue units.

## Goal
Produce a verified register of remaining stubs / log-only stand-ins / missing-media / disclosed gaps across current `main` `agent-kit/native/Sources` (+ `Resources` where present), so the final audit knows exactly what is implemented vs disclosed.

## Method
1. Use the latest public repo `main` tarball or GitHub API (like F05) for source truth; note the commit SHA and timestamp checked.
2. Scan `Sources/*.swift` for stubs/log-only/placeholder paths the code itself discloses: patterns like `// stub`, `stand-in`, `log-only`, `logs only`, `not implemented`, `placeholder`, `TODO`, `FIXME`, `WB_TrickList`, `MP_MainGame_Runskill`, missing-asset fallbacks, etc.
3. Cross-check against existing disclosure lists in F01/F02/F03/F04/F05-level knowledge and `context/*` docs if present. Verify each entry with exact `file:line` and short quoted/logging line (do not list speculative items without code evidence).
4. Produce a table grouped by area (U14 menu, U16 settings, U17 match/cards/coinflip, souls/bar, VFX, settings SFX, etc.) with columns: ID, file:line, observed stub/fallback behavior, gameplay impact, status (pre-existing/accepted disclosure vs post-20 follow-up/open), suggested next step. Distinguish genuinely visible-impacting gaps from harmless log-only UI.

## Constraints / honesty
- Windows only: no Xcode/swiftc/simulator/device; mark all runtime/Mac verification PENDING MAC; no fabricated evidence.
- Do not modify source; do not claim a gap is fixed unless verified in current main source.

## Deliverable
`F09_GAP_REGISTER.md` with checked main SHA, method/commands, table, counts, and concise top open items (plus PENDING MAC disclosure).
