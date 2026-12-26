# Task F08 — Context docs sync B (post-20 follow-up)

- **Unit:** F08 (post-20 follow-up; does NOT change the task4 20-unit ledger and is never counted in X/20)
- **Agent role:** agent-3
- **Report file:** `F08_DOCS_SYNC_B.md` (workspace root)
- **Workspace:** `C:\agent-kit` (Windows RDP)
- **Ownership:** You own `F08` only. Edit only the two docs below in this workspace. Do NOT edit any `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, queue/current-task files, or game source. Do not assign/queue tasks.

## Goal
Bring these stale context docs in line with verified facts from the F05 refresh:
1. `context/v12-unit-plan.md`
2. `context/evidence-ledger.md`

## Verified facts to use (as of 2026-12-25 ~24:00 UTC; do not invent beyond this)
- Accepted ledger is **16/20 = 80%**: accepted U1–U13, U15, U18, U19; remaining/pending **U14, U16, U17, U20**.
- `context/v12-unit-plan.md` header/rows are stale (says 55%, 9/20, 2026-12-24). Update statuses to reflect accepted units vs PENDING U14/U16/U17/U20. Cross-check accepted facts against `context/u15_audit.md`, `TASK.md`-era context, and docs already present; cite what evidence exists. Do not mark U14/U16/U17/U20 accepted.
- U14 source merged (`WB_GameMenu` pause overlay), U16/U17 fixes merged, all three Mac simulator verification **PENDING** acceptance evidence (runs in progress/awaiting report+shots). U18/U19 accepted only for the pre-final IPA; final rebuild/revalidation **PENDING FINAL**.
- `context/evidence-ledger.md` is currently only the 2026-12-22 intro/bar ledger. Add a v1.2 section/table with accepted unit rows (U1–U13, U15, U18, U19 at high level with evidence sources known), PENDING rows (U14/U16/U17/U20), static-disclosure notes (U14 TrickListButton log-only, Quit→Title stand-in; F01–F05 post-20 follow-ups; F02 Bar_Souls complete 198,794 bytes/162 rows/unused at runtime; F03 specialEffect gating scope; F04 match widget gaps), and clearly mark Mac/device/final-IPA evidence as PENDING where not available on Windows.
- `Resources/text/Bar_Souls.json` complete: 198,794 bytes, SHA-256 `facd740e601d9957b918db177ef809e095ef2738bacdf6306ce1ddeb511d3670`, 162 rows, 15 languages; runtime soul data embedded in `Rules.swift`.

## Rules
- Preserve structure/tone; targeted edits. If workspace docs differ from current `main`, verify via GitHub public tarball/API and report base; note drift.
- Report exact diffs/line references in `F08_DOCS_SYNC_B.md`, list edits per file, and mark unknown/final facts PENDING (no fabrication).
