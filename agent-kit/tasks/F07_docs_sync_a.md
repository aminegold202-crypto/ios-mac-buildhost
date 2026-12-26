# Task F07 — Context docs sync A (post-20 follow-up)

- **Unit:** F07 (post-20 follow-up; does NOT change the task4 20-unit ledger and is never counted in X/20)
- **Agent role:** agent-2
- **Report file:** `F07_DOCS_SYNC_A.md` (workspace root)
- **Workspace:** `C:\agent-kit` (Windows RDP)
- **Ownership:** You own `F07` only. Edit only the three docs below in this workspace. Do NOT edit any `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, queue/current-task files, or game source. Do not assign/queue tasks.

## Goal
Bring these stale context docs in line with verified current facts (F05 refresh findings):
1. `SESSION_CONTEXT.md`
2. `context/status.md`
3. `context/release_notes.md`

## Verified facts to use (as of 2026-12-25 ~24:00 UTC; do not invent beyond this)
- Accepted ledger is **16/20 = 80%**: accepted U1–U13, U15, U18, U19; remaining/pending **U14, U16, U17, U20**.
- U14 (`WB_GameMenu` pause overlay), U16 (settings sim verify), U17 (match E2E sim verify) source fixes are on `main`; their Mac simulator verification is **PENDING** (runs were still in progress / awaiting acceptance evidence). Do not claim them accepted.
- U18/U19 accepted evidence is for the **pre-final** IPA; a final IPA must be rebuilt/revalidated after U14/U16/U17 acceptance. Do not cite old SHA/size as final; mark final IPA facts **PENDING FINAL REBUILD**.
- U15 accepted: `SYS_VERSION_000 = Ver.1.0.2`, `Sources/Flow.swift` uses `sysT("SYS_VERSION_000")`, not literal 1.0.0.
- `Resources/text/Bar_Souls.json` is complete/valid: **198,794 bytes**, 162 rows × 15 languages, SHA-256 `facd740e601d9957b918db177ef809e095ef2738bacdf6306ce1ddeb511d3670`. Remove/fix old "truncated at 152,064 bytes mid-row" claims; note runtime soul data is embedded in `Rules.swift` (file currently unused at runtime).
- F01–F05 follow-ups are completed/static audits (post-20, not counted in X/20); F06–F10 in progress (post-20).
- Mac verification/device/final package evidence is not available on Windows; mark accordingly.

## Rules
- Preserve document structure/tone; make targeted factual edits, not wholesale rewrites.
- If the workspace file differs from current `main` context docs, verify via GitHub public tarball/API (like F05) and report the base you used; note any drift.
- Report exact diffs/line references in `F07_DOCS_SYNC_A.md`, list what changed per file, and mark remaining unknown/final-IPA facts as PENDING (no fabrication).
