# Task F04 — Remaining match widget gaps / U17 disclosure audit (post-20 follow-up; not counted in X/20)

- **Unit:** F04 (post-20 polish; does NOT change task4 20-unit ledger)
- **Agent role:** agent-4
- **Report file:** `F04_MATCH_GAPS.md` (workspace root)
- **Workspace:** full Windows source copy `C:\agent-kit`; no Xcode (mark Mac items PENDING MAC).

## Context
U17 match E2E had disclosures/missing widgets: `MP_MainGame_Runskill`, `DG_Pick` WB widget absent, `WB_MainGame_RunSkill.json` present in resources, `T2DArray_Choise_*` hand assets missing, and possible match hand/card feedback gaps. U14/U16/U17 Mac runs are owned elsewhere — do not redo their verification or edit `TASK.md` progress. U17 source fixes (`MatchCards.swift`, `MatchFlowUI.swift`) may still be in Mac verification; you may inspect current workspace sources and make only clearly scoped fixes in `Sources/MatchCards.swift`, `Sources/MatchFlowUI.swift`, and/or `Sources/MatchWorld.swift` (avoid `MatchUI.swift` unless unavoidable; if so keep minimal and documented). Do not touch `WB_GameMenu` menu code or Settings.

## Goal
Audit current merged U17 source against real resources and implement safe match widget/feedback closures that are clearly evidenced:
- Determine whether `WB_MainGame_RunSkill.json` can/uses the real card-run skill overlay when a card is used; wire it if reference evidence supports it and it does not break existing card callbacks/timers.
- Confirm `DG_Pick` behavior/fallback (world glass hit test + guide) and document missing widget truth; improve fallback only with real available assets (e.g. guide/label already used).
- Check hand/card info panel, Focus/Back paths, and coin-flip/timer cleanup for any concrete remaining bug; fix only concrete evidence-backed issues.

## Verification / Deliverable
- Static checks on Windows only; mark Mac compile/simulator checks **PENDING MAC**. Never fabricate Mac output.
- Write `F04_MATCH_GAPS.md`: exact file:line changes + rationale, reference/resource evidence, verification, remaining gaps/disclosures, final summary. Save early and update as you go.
