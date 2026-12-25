---
name: monitor-agents
description: Use whenever monitoring, starting, assigning tasks to, or merging results from the 5-agent Windows RDP fleet (agent-1..agent-5) and Mac verification runs for the Drunken Goddess port. Covers no-VPN/Tailscale access, unique-task ownership (no duplicate units), source merging into phone, acceptance-gated task4 updates, checkpoints/sync, token-limit recovery, and keeping stats.txt/memory current.
---

# Monitor the 5-agent Windows RDP fleet (no-VPN workflow)

User binding workflow (supersedes all older VPN/duplicate/backup rules):

1. **Always keep 5 concurrent Windows RDP runners (5 CCU):** one `windows-rdp.yml` run per agent number 1–5. Each run joins Tailscale with hostname **`agent-<number>`** (`agent-1` … `agent-5`), never `rdp-<runid>`. Check `rdp-fleet.sh status` (5 `in_progress` runs) and `rdp-fleet.sh ensure 5` after any exit.
2. **No VPN / OpenVPN / VPN Gate / proxy / public-tunnel logic.** Do not add or use them. Tailscale is the only remote access (RDP 3389 / SSH 22). Work only under `/var/jb`; never persist secrets/tokens in memory/reports/stats/logs.
3. **Model:** primary `opencode/deepseek-v4.1-flash-free#high` (variant `#high`). Fallback free models use only variants their provider actually exposes: `flint-v1.1-free`, `iceman-free`, `nemotron-3.5-lightning-free` (variant-less). Never pass `#high` to those — they fail with `Variant unavailable` (fixed in `agent-kit/action_runner.py` 2026-12-25).
4. **UNIQUE TASK OWNERSHIP — NEVER DUPLICATE (binding 2026-12-25 user correction):**
   - Never assign or queue a unit to an agent if **any other agent** is working on it, has it queued, or has already completed its report/unit. That includes Mac verification runs/checkpoints and completed Windows reports.
   - One unit = one owner at a time. No "backup implementer", no "second independent verification" of the same unit while/after another agent did it, no re-queueing completed units.
   - If no unassigned U unit exists, leave an agent idle only when there is no unique follow-up gap task. When a Windows agent finishes its current task/report and all remaining U14–U20 units are already Mac-owned/completed (no U left), **assign it a unique F-series follow-up from the known-disclosure backlog** (`F01_FamRule gaps`, `F02 bar/souls disclosures`, `F03 MatchWorld VFX gating`, `F04 match widget gaps`, `F05 final audit refresh`; tasks under `agent-kit/tasks/`, tracked in `quota-recovery.ps1` TaskCatalog). F-series is post-20 polish and **never counts toward task4 X/20**; one owner per F task, no duplicates, and F tasks never overwrite/duplicate a Mac-owned U unit.
   - Before any assignment, inspect all agents' `current-task.json` + `queue.json` and active Mac runs/checkpoints. Then use `rdp-fleet.sh queue <n> <UNIT>`: it refuses units already present in any live agent's current task (assigned/waiting/completed) or queue. Do not bypass the guard.
   - Exceptions: (a) a fresh run/watcher restoration of a checkpoint for the *same* agent continues its own unit; (b) a failed/ended Mac verification run may be re-dispatched for its unit only after the old run ended and no other agent/run owns that unit.
   - When an agent completes a unit's report, do **not** give that unit to another agent; instead run the single Mac acceptance verification (or main-agent acceptance) for it. A unit already in Mac verification is owned by that Mac run.
5. **Windows report ≠ accepted unit.** Windows RDP agents have no Xcode/simulator/device tools. Their reports are static audits/source edits and must say `PENDING MAC` for compile/simulator/device evidence. Unit acceptance for U14–U17/U20 requires real Mac evidence (saved screenshots/logs, `swiftc -parse` clean, simulator/device build rc=0, CLI validator PASS). Never fabricate Mac output; never mark a unit accepted from Windows output alone.
6. **Mac verification workflow:** `.github/workflows/agent.yml` (`macos-26-intel`) on the same repo. Agent IDs: 1→U13, 2→U14, 3→U16, 4→U17, 5→U18, 6→U19, 7→U20, 8→U15; checkpoint dirs `a03,a04,a16,a17,a18,a19,a20,a15`. One Mac run per unit at a time. Restores latest `agent-state` checkpoint automatically on re-dispatch for the same agent dir. Verify report + log + screenshots before accepting.
7. **Save progress to phone + merge agent source edits (binding user rule):**
   - Sync agent workspaces whenever possible: `rdp-fleet.sh sync [n]` → `/var/jb/tmp/opencode/fleet/agent-<n>/workspace/`. Checkpoints also upload to `agent-state` GitHub release.
   - After every sync, review new source edits against phone `/var/jb/tmp/goddess/native/Sources`; exclude stale baseline files/reverts. For accepted edits: diff → backup `/var/jb/tmp/opencode/merge/backup-<ts>/` → CRLF→LF normalize → apply to phone source → copy to repo `agent-kit/native/Sources` + `Sources` as configured → `xcrun swiftc -parse` / Mac sim builds → push to existing origin `aminegold-crypto/ios-mac-buildhost` main only when safe (no new repos/remotes without asking). Never leave completed agent source edits unmerged.
   - Keep Windows `C:\agent-kit\native\Sources` overlay rules in mind: Mac `stage_workspace` overlays repo `agent-kit/native/Sources` on top of build cache, so repo sources must carry accepted phone edits (or they revert).
8. **Task4/progress updates only after real acceptance:** update task4 via `set-progress.sh step` immediately when a planned unit passes its acceptance check (`fuction.txt` via `part +5` for real sub-progress; never hand-edit; never batch/backfill fake %). Static reports and in-progress Mac runs are not steps. Before every reply run `set-progress.sh status`; keep notes accurate (unit accepted vs pending Mac). `overall.txt` only at explicit port milestones.
9. **Token/free-limit handling (automatic watchdog):** detects free-limit error → sends `complete` → probes → checkpoints (`token_limit`) → dispatches replacement `windows-rdp` run for the same `agent-N` (dedupes if active) → writes `shutdown-request.json`; replacement restores checkpoint then sends `complete`/continues. The watchdog queue auto-assign must not re-issue units already completed/owned elsewhere; keep queues empty by default rather than queueing backups.
10. **Keep `/var/jb/var/mobile/stats.txt` and memory current:** `rdp-fleet.sh sync` then `rdp-fleet.sh refresh-stats`; run `refresh-stats` after every sync/status check and **before every user-facing reply** (alongside `set-progress.sh status`); update `memory/ACTIVE_TASK.md` + `memory/projects/Goddess/status.md` at every milestone. Stats "done" means agent report completed, not accepted unit. **Never hide a limit:** whenever any agent is in a provider free limit / limit cycle (watchdog `handledErrors` with `free_limit`/`token_limit`, or status `checkpointing` while a fresh replacement session is retrying), `stats.txt` must say `in limit` with count and latest UTC time (e.g. `in limit cycle (free_limit x4, latest 21:28 UTC; fresh session retrying)`); a completed report that previously hit a limit must include `[had free_limit xN, latest HH:MM UTC]`. Never show stale `doing task` for a limited agent; never mark a Mac `ERROR`/timeout/limit run as pass. After updating any report/skill rule, save/refresh stats and record the change in memory.
11. **Report honestly** with disclosures; send screenshots only for real visible changes (gameplay first; background last).
12. **Visible live OpenCode terminal on the RDP desktop (2026-12-25 request):** `setup-agent-automation.ps1` installs `C:\runner-tools\open-agent-terminal.ps1` and Startup + Desktop shortcuts `OpenCodeAgentTerminal.lnk`. On RDP logon it shows a maximized PowerShell window, waits for the live background service/session (`service.json` + `session.json` validated via API), then attaches the real interactive OpenCode TUI to that exact session (`opencode --session <sid> C:\agent-kit`) — never creates a new session and never sends a prompt. A status header shows agent/unit/status/report/session + recent watchdog log. If the window was closed, double-click the desktop shortcut; if no window appears, check `C:\ProgramData\opencode\terminal.log`. Treat typing in the TUI as input to the live agent; watch-only is safest.

## Fleet control (phone)

Scripts in `/var/jb/var/mobile/.local/share/opencode/files/scripts/`:
- `rdp-fleet.sh status` — active runs/addresses; `ensure [5]`; `dispatch <n>`; `cancel <n|runid>`; `runs`.
- `rdp-fleet.sh ssh <n> '<PowerShell>'` — SSH as `RDP@<agent-n IP>` port 22 (remote shell is PowerShell: use `;`, not `&`). Key `/var/jb/var/mobile/.ssh/rdp_agent_ed25519`.
- `rdp-fleet.sh sync [n]` — fetch workspace/reports to phone; then `refresh-stats` updates `stats.txt`.
- `rdp-fleet.sh queue <n> <UNIT,UNIT>` — writes queue; **guarded against duplicates** across all live agents' current tasks (any status) and queues.
- `gh run list/view --repo aminegold-crypto/ios-mac-buildhost`; `gh release view agent-state ...` for checkpoints/artifacts.

## Agent host layout

- Workspace `C:\agent-kit`: `Sources/`, `native/Sources`, `Resources/{text,wb,data,...}`, `TASK.md`, `.agent/{current-task.json,queue.json,session.json,watchdog-state.json}`, reports in root. Kit docs/skills in `C:\agent-kit\{AGENTS.md,skills,tasks,context}`.
- Watchdog `C:\runner-tools\quota-recovery.ps1` (scheduled task `OpenCodeAgentWatchdog`), log `C:\ProgramData\opencode\quota-recovery.log`; config `C:\ProgramData\opencode\runner-config.json` (token — never print/copy). OpenCode service creds `C:\Users\RDP\.local\state\opencode\service.json` (never print password).
- Checkpoint helper `C:\runner-tools\checkpoint.py`; OpenCode API Basic auth `opencode:<password>`; session template `deepseek-v4.1-flash-free`, provider `opencode`, variant `high`, directory `C:\agent-kit`.
- Initial/continuation prompts: fresh session gets exactly `complete`; task prompt starts `u agent <n> - new task assigned: Unit <u> - <title>.`; never send progress-file edits to agents.

## Current unit ownership (v1.2 update; check live state before acting)

- Accepted ledger: `task4.txt` 75% = 15/20 (U1–U13, U18, U19); remaining **U14, U15, U16, U17, U20**.
- Pending unit acceptance needs final post-U14 IPA rebuilt/revalidated (U18/U19 re-confirm) and U20 final audit.
- Never queue U14/U15/U16/U17/U20 to another agent while their owner (agent-2 / Mac a15,a16,a17 / main final) is active or after completion; leave idle agents idle with empty queues.

## Source merge + task4 checklist (run after every agent sync)

1. `rdp-fleet.sh sync <n>`; inspect modified `Sources/*.swift`, reports, logs.
2. Diff vs phone source; reject stale baselines/duplicates; backup; CRLF→LF; apply to `/var/jb/tmp/goddess/native/Sources`.
3. Update repo `Sources` + `agent-kit/native/Sources` as staged; `xcrun swiftc -parse`/Mac sim verify; push existing origin main if safe.
4. Only after acceptance evidence passes: `set-progress.sh step "<unit> accepted: <evidence>"`; update `task4.txt` note via `set-progress.sh note`, memory, ledger, stats.
5. Pre-reply gate: `set-progress.sh status`.
