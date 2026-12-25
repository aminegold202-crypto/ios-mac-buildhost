# ACTIVE TASK (read this first every session)

Last updated: 2026-12-23 16:30 UTC

## Live task files (one file per task — never overwrite an unfinished one)

Check `sh /var/jb/var/mobile/.local/share/opencode/files/scripts/set-progress.sh status` / `list` and the live task files before trusting this summary.

- **`/var/jb/var/mobile/task.txt` — 0% (new, session `ses_d5c66b4e9ffe7WJUhb8KvclUlA`)**
  Note: `Read repo layout and source/config inventory for iOS port unit 1 (iOS project config)`.
  Session inspecting Unreal Engine 5.8 iOS build toolchain sources copied to `/var/jb/tmp/av43/ue58/` and `/var/jb/tmp/av43/ue58full/` (XcodeProject*.cs, ProjectParams.cs, AppleToolChain.cs, IOS* / Apple* platform automation). No project-specific notes yet.
- **`/var/jb/var/mobile/task4.txt` — 35% (PROGRESS_STEP=5; Goddess v1.2 update)**
  Note: `U8: sim build rc=0 after sync; running match-entry sim shot + HUD log`.
  Plan/unit table: `memory/projects/Goddess/v12-unit-plan.md`; evidence `/var/jb/tmp/goddess/v12-{delta-evidence,inventory}.md`; project log `memory/projects/Goddess/status.md`.
  Units 1–7 DONE (settings evidence/model/UI/HardModifiers/applied settings, baseline sim build); U8 (`MatchUI.swift`, `MatchCards.swift`, `WBView.swift` ~16:15 UTC) compiles on Mac simulator; sim match-entry screenshot + HUD log running. Contact sheets/shots `/var/jb/tmp/goddess/m8*.png`; `m8f_badge.png` latest (15:49). Resume: sync `Sources/*.swift` to Mac `/Users/runner/gd/native2`, run `simrun.sh`/`fetchshot.sh` or `v12matchtest.sh`, verify HUD log + shot, then `step` U8 and continue units 9–20.
  Note: `overall.txt` remains 25% (Goddess port overall, explicit milestones only).
- **`/var/jb/var/mobile/task5.txt` — 60% (PROGRESS_STEP=20; Madeira build 22)**
  Note: `CI rerun attempt 2 queued: dxmt, runtime moltenvk, runtime kosmickrisp`.
  Context in `memory/projects/Madeira/status.md` (build 22: DXMT iOS 16.5 fallback MSL namespace fix + idempotent JIT debugger detach; local host checks pass). When CI green: download `Madeira-ipa` artifact, `python3 /var/jb/tmp/opencode/validate_madeira.py <ipa> 22`, then replace canonical `/var/jb/tmp/madeira/Madeira.ipa`. Watch logs `/var/jb/tmp/opencode/watch_51343266186.log`, `watch2_51279121010.log`.

No `task2.txt`/`task3.txt` currently (completed and removed). Active pointers per session live in `/var/jb/tmp/av43/active-task-<OPENCODE_SESSION_ID>` with legacy mirror `/var/jb/tmp/av43/active-task`; all script writes are lock-serialized (stale lock dir `/var/jb/tmp/av43/.lock` can be removed).

## Progress tracking (summary — full rules in `skills/task-progress/SKILL.md`)

- `task.txt`/`taskN.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh` are ONLY for big/long multi-step tasks. Small/one-off tasks never touch them.
- New big/long task: first tool call `sh $S start --new-task "<task>"` -> next free task file at 1%. Continuations ("complete", "continue", "finish", "resume", ...) are the SAME task: never call `start`; keep percent; if active is 100% and another file is unfinished use `list` + `use <n>`.
- `set-progress.sh`: `part <0-100> ["<note>"]` sets `fuction.txt` = % progress of the current +step increment (0–100, multiples of 5, max 95; `start`/`step` -> 0%, `done` -> 100%, `note` keeps it); `step "<completed unit + next>"` advances active task by `PROGRESS_STEP` (default 5); `done` requires >= 100-step (no fake jumps); `overall <pct> "<note>"` only explicit milestone, port/reconstruction projects only.
- Real % = completed planned deliverable units with passed acceptance evidence (research/planning/helper edits/status/memory never `step`; max 3 tool batches without a step, else `note`). Audit and backfill before every user-facing reply (`set-progress.sh status`).
- Skills: `task-progress`, `session-continuity`, `user-instructions-first`, `faithful-reconstruction`, `ios-port-playbook`; global `AGENTS.md` mirrors them.

## Critical rules

- Explicit user stop/cancel/don't/change-plan instructions are binding immediately — stop, record state, reply; they override auto-resume (skill `user-instructions-first`).
- Never persist secrets/tokens/passwords in memory; refer to secret names only.
- Work only under `/var/jb` (no files outside it); heavy builds on Mac (`macssh`) or GitHub Actions, never phone.
- Deliver exactly ONE IPA per build under one canonical filename; no alias copies.
- Never create GitHub repos / push new remotes / upload without asking first (user rule after DrunkenGoddess-iOS deletion).
- Never tell user to reinstall an IPA that already has the changes; check installed bundle version + device log first.
- Photos/screenshots are for the user: only send when a real visible change occurred; gameplay/match changes first, background/scenery last.
- Report honestly: never present rebuilt/simplified/placeholder UI as the original game; disclose deviations.
- Project notes: `memory/projects/Goddess/` (status, evidence-ledger, v12-unit-plan), `memory/projects/Madeira/status.md`, `memory/projects/MyDystopianRobotGirlfriend-Unity-iOS/` (completed 0.98.2), `memory/projects/work-accounts/notes.md`.

## Completed/paused background (details in project files)

- **Goddess native port**: canonical IPA `/var/jb/tmp/dg/DrunkenGoddess.ipa` (391,246,782 B, 2026-12-23 00:25); v1.2 update in progress via task4 (see above). Source `/var/jb/tmp/goddess/native`, Mac build `/Users/runner/gd/native2`. See `projects/Goddess/status.md`, `evidence-ledger.md`.
- **Madeira build 20/21**: build 20 delivered (keychain entitlements + itch retry/pacing); build 21 fixed i386 Wine patch-stack idempotency; build 22 in progress (task5). See `projects/Madeira/status.md`.
- **MDRG native Unity port 0.98.2**: delivered canonical `/var/jb/tmp/mdrg/MDRG.ipa` (897,850,769 B, sha256 `f80fe36d…38e`), prerelease `ios-build-19`; see `projects/MyDystopianRobotGirlfriend-Unity-iOS/status.md`.
- **Moonlight/Sunshine public-host task**: ACTIVE again per user request. Repo `aminegold1970-bot/ios-mac-buildhost` main at `d9f3e68`; live run `51667415451` (`windows-moonlight`) patches Sunshine to advertise plaintext `rtsp://` (binary patch offset `0x7160D`) and masks password in logs; phone Moonlight saved-host cert/UUID updated to match current run. Keep live runs alive unless intentionally replacing.
- **work-accounts**: `mobile/work/` accounts + time-limited auto-login links; never store link/token strings. See `projects/work-accounts/notes.md`.
