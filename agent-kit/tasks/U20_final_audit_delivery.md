# Task U20 — Final audit + delivery (Drunken Goddess native iPhone port v1.2)

- **Unit:** U20 (of 20; final +5% of task4)
- **Role:** MAIN AGENT ONLY (orchestrator) — agents must NOT touch task-progress files
- **Report file:** `U20_FINAL_AUDIT.md` (workspace/memory), plus updates to project memory

## Goal
Close out the v1.2 update:

1. **Verify all units U1–U19** are accepted with evidence (no pending row without an explicit
   disclosure). Audit the DONE rows against `/var/jb/var/mobile/task4.txt`:
   - `set-progress.sh status` / `list` — confirm task4 percentage == number of accepted units × 5%;
   - backfill any missing `step` calls with separate calls (never batch units); lower inflated
     percent immediately if a unit is not actually done.
2. **Update project memory:**
   - `memory/projects/Goddess/status.md` — final v1.2 state, deliveries, known gaps;
   - `memory/projects/Goddess/evidence-ledger.md` — updated evidence/disclosures for v1.2;
   - `memory/projects/Goddess/v12-unit-plan.md` — mark all rows DONE with evidence, or
     explicitly disclose what is not.
3. **Update `overall.txt`** only via explicit milestone call
   (`set-progress.sh overall <pct> "<note>"`) if a real overall milestone was reached;
   task steps never move overall.
4. **Final delivery summary** for the user:
   - canonical IPA path + size + sha256 + version,
   - what changed in v1.2 (settings 1.0.1, pause menu, View Hand, HardModifiers, text/version),
   - verification evidence (sim shots/logs, validator pass),
   - remaining gaps/disclosures (original 3D approximations, missing assets, truncated
     `Bar_Souls.json`, out-of-scope features),
   - one IPA only under `/var/jb/tmp/dg/`.
5. Finish with `set-progress.sh done "<result>"` only when everything is truly validated, and
   record final status in memory (`ACTIVE_TASK.md` / project notes as appropriate).

## Acceptance check (unit U20)
- Ledger/status updated with disclosures;
- `set-progress.sh status` audited and consistent (task4 % == accepted units);
- single canonical IPA exists and is the validated build.


## Windows RDP pre-audit mode (2026-12-25)
Agent-5 runs on a Windows RDP host without access to phone `/var/jb` files or task-progress
scripts. In this mode produce `U20_FINAL_AUDIT.md` as a **pre-audit**: verify the unit evidence
present in the workspace/context (reports, `context/v12-unit-plan.md`, `evidence-ledger.md`,
release notes), list what is accepted vs pending/disclosed, check the source/report consistency,
and prepare the final delivery summary skeleton. Do **not** edit task-progress files, memory on
phone, or run `set-progress.sh`; the main agent owns the final U20 audit, ledger/status updates,
`set-progress.sh done`, and final IPA delivery check.

---

## Combined full-source verification run (2026-12-26 — user instruction: verify ALL updated source at once, not per-unit sim runs)

This Mac run is the single combined verification run for current `main` (includes U14 visibility fix, U17 remote-touch conformances, F01 FamRule modal/help, F03 MatchWorld VFX gating, F04 MatchCards/MatchFlowUI fixes, F06 pickGlass cancel guard). Do NOT split into per-unit simulator runs.

1. Record the checked-out `main` commit SHA and confirm the workspace `Sources/` include all merged fixes (`grep` for `pickCanCancel`, `modalScope`, `famCloseOverlaysNow`, `fxOn`, `DGRemoteTouchable`, and `GameMenuOpenButton` visible on DrawCards + LoadingPause).
2. Static/compile: `xcrun swiftc -parse Sources/*.swift` rc=0; `sh build.sh simulator` rc=0. Record logs.
3. One simulator install/run covering all updated features with real `/touch` + logs + screenshots in `shots/`:
   - **U14 menu**: cards phase (`DG_SCREEN=match DG_MATCHPHASE=cards DG_DEAL=0,1,2,3 DG_NOGUIDE=1`) -> tap MENU -> `Match: GameMenu open ... cards=4` -> screenshot WB_GameMenu; Settings -> screenshot WB_Setting; Back -> closes and returns to same card state; Title confirm Yes/No; Quit confirm; also LoadingPause/View Hand (`DG_MATCHPHASE=famRule DG_DEAL=0,1,2 DG_FAM=viewhand DG_FAM_DELAY=2.0 DG_NOGUIDE=1`) MENU visible + opens.
   - **U17 match E2E**: post-fix remote `/touch` cards hand run (select/use cards, all 10 trick cards in a card-covering run or as many as feasible), bottle tray/draw/glass pick/drink, FamRule suggestion + View Hand + change/accept, round-end/growth/result and win/lose/game-over where reachable, pause freeze (`menuPaused`/pause logs).
   - **F01/F04/F06 merged runtime checks**: FamRule help modal visible (FamTrickHelp / UDGHelpPage), MatchCards/MatchFlowUI fixes, `pickGlass` cancel=false ignores outside tap while cancel=true cancels.
   - **F03**: note whether SpecialEffect on/off gating is observable without the parked U16 settings UI (static/source trace acceptable if settings screen not exercised; label honestly).
4. Build/package candidate IPA in workspace: `sh build.sh device` rc=0; `sh package.sh DrunkenGoddess.ipa` (or workspace script); validate zip/bundle/version/arm64/ad-hoc with available tools (`context/validate_ipa.sh` if usable here); record size + sha256. Note this is a workspace candidate for the main agent to install as canonical IPA (phone paths unavailable here).
5. Write `U20_FINAL_AUDIT.md` incrementally (update early/often) with verified/partial/unknown status, exact commands/log lines, screenshots list, disclosures, and final delivery summary. Do NOT edit task-progress files/memory and do NOT push or create repos. Finish with a concise summary.
