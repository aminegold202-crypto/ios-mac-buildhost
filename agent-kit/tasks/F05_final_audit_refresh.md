# Task F05 — Final audit refresh against current main (post-20 follow-up; not counted in X/20)

- **Unit:** F05 (post-20 audit refresh; does NOT change task4 20-unit ledger)
- **Agent role:** agent-5
- **Report file:** `F05_FINAL_AUDIT_REFRESH.md` (workspace root)
- **Workspace:** full Windows source copy `C:\agent-kit`; no Xcode (static evidence only).

## Context
U14 source was merged into repo main (commit `e8bbe84`, plus stats/skill rule commit `229afed`) and Mac U14 verification run `51852455808` is in progress. U16 Mac continuation `51848169843` and U17 Mac replacement `51851510999` are in progress. Accepted ledger is 16/20 (U1–U13, U15, U18, U19); remaining acceptance is U14, U16, U17, U20. U20 final audit can only be finalized after Mac evidence + final rebuild/revalidation, but the pre-final audit must be current.

## Goal
Refresh the final-audit state without editing game source code:
- Produce `F05_FINAL_AUDIT_REFRESH.md` summarizing: current accepted 16/20 ledger, exact pending owners/runs and evidence needed for each, current main commit/source state, canonical IPA status (what must be rebuilt/revalidated), and any inconsistencies/stale docs/conflicting reports in the workspace/context.
- Verify whether existing U18/U19 evidence/reports still apply to pre-final IPA and list exact final checks required after U14/U16/U17 acceptance.
- Identify any remaining unowned blocker (separate from post-20 follow-up F01–F04) and give concrete file:line/command next actions. Do not claim final 20/20 is done; do not edit task progress files or source.

## Deliverable
Write `F05_FINAL_AUDIT_REFRESH.md` with clear PASS/PENDING/FAIL table, blockers, and next actions. Save early and update as you go. Never fabricate Mac/device evidence.
