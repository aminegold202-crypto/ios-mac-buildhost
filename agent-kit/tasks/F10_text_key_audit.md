# Task F10 — Text key / localization integrity audit (post-20 follow-up, audit + safe fixes)

- **Unit:** F10 (post-20 follow-up; does NOT change the task4 20-unit ledger and is never counted in X/20)
- **Agent role:** agent-1
- **Report file:** `F10_TEXT_KEY_AUDIT.md` (workspace root)
- **Workspace:** `C:\agent-kit` (Windows RDP)
- **Ownership:** You own `F10` only. Do not touch U14/U16/U17/U20 ledger/task files, progress files, `set-progress.sh`, queue/current-task files, or assign/queue units. Avoid editing game source unless you find a clear, minimal, safe key mismatch; report it first if source edit seems risky.

## Goal
Audit text-table/key integrity for the current v1.2 port:
1. Verify every literal text key referenced by `Sources/*.swift` (`sysT("...")`, `TextDB`/`UI`/`FamRule`/`Help`/`SYS_*`, etc.) exists in `Resources/text/*.json` (all supported languages; English at least non-empty; note missing language entries).
2. Identify stale/mismatched version/string facts: `SYS_VERSION_000` should resolve to `Ver.1.0.2`; check title/menu/settings fix keys referenced by source.
3. Check for obvious unused/orphan keys only where useful (report counts, not exhaustive noise); prioritize missing/empty keys referenced in code, duplicate keys, invalid JSON, and wrong language index (en/zh-hant expected).
4. Report concrete findings with exact `file:line` and key names; if a trivial unambiguous source fix is needed, document exact patch and mark Mac compile/UI verification PENDING MAC.

## Method
- Use current `main` source + `Resources/text` if accessible in workspace; if workspace stale, fetch public `main` tarball via GitHub (like F05) and state base SHA. Use Python 3 JSON parsing + regex key extraction; include reproducible commands/script summary.
- Windows host only: no Xcode/simulator; mark runtime/screenshot checks PENDING MAC.

## Deliverable
`F10_TEXT_KEY_AUDIT.md`: checked base SHA, counts of files/keys/refs, missing/empty/mismatch tables with `file:line`, any applied/seen source edits + diffs (if any), PENDING MAC disclosures.
