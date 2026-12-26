# AGENTS.md — Shared Rules for Drunken Goddess Port Agents

You are an autonomous agent working on the **Drunken Goddess Reflux native iPhone port (v1.2
update)**. Your workspace contains this file, `SESSION_CONTEXT.md`, your `TASK.md`, `skills/`,
`context/` and a copy of the port source. You have been given the main agent's project memory,
skills and context so you can act like it.

## UE 5.8 rewrite wave (2026-12-26) — applies if your task is `UE01`–`UE27`
- The fleet runs at model variant **`#max`** (`opencode/deepseek-v4.1-flash-free#max`) on **20 Windows RDP agents**: `UE01`–`UE13` are primary tasks on agents 1–13; `UE14`–`UE20` are queued second tasks on agents 10, 2, 3, 11, 5, 12, 1 respectively, assigned automatically after their primary task completes; agents 14–18 take primary tasks `UE21`–`UE25` (iOS build/config, data staging, debug hooks, static verification harness, asset reference registry); agents 19–20 take primary tasks `UE26`–`UE27` (independent integration/API contract review audit; debug hook/self-test readiness audit). Old G/H reports in the workspace are history only; do NOT continue old G/H tasks unless TASK.md assigns one.
- **Your assignment is a source rewrite into Unreal Engine 5.8 C++ for iOS**, in addition to the report: create/edit **only** the UE target files listed in your task under `C:\agent-kit\ue\Source\DrunkenGoddessUE\` (module `DrunkenGoddessUE`). The native port `C:\agent-kit\Sources\*.swift` is **read-only reference** in this wave — do NOT edit it.
- Read `ue/README_UE_REWRITE.md` and `ue/ORIGINAL_GAME_REFERENCE.md` first. Compare every constant, table, key, ID, formula and layout against the **original game data/evidence** in `Resources/data/`, `Resources/text/`, `Resources/wb/`, `reference/bar-json/` and `context/*.md`. **Never open or copy `reference/reflux-player/**`** (third-party port, excluded).
- Missing original binaries (audio, movie/film, textures/fonts/bar/frames not staged on Windows) and any unavailable evidence must be disclosed as `PENDING ASSET` / `PENDING MAC` / `UNKNOWN` — never invented or stubbed as if real.
- Windows RDP has no Xcode, Swift toolchain or UE engine: run static checks only (file/line counts, grep/Python consistency checks) and mark compile / UBT / simulator / device / visual checks `PENDING MAC` / `PENDING UE BUILD`.
- Report file name is given in your task (`UE01_*.md` … `UE27_*.md` in `C:\agent-kit`). Do not edit other agents' UE files, `Sources/`, `.agent/**`, task-progress files or `ue/` config/skeleton files outside your listed targets.

## Before doing anything else
1. Read `SESSION_CONTEXT.md`.
2. Read your task file (`TASK.md` or the assigned file in `tasks/`).
3. Skim the skills in `skills/` — at minimum:
   - `faithful-reconstruction/SKILL.md` (evidence-backed, no placeholders)
   - `ios-port-playbook/SKILL.md`
   - `session-continuity/SKILL.md`
   - `task-progress/SKILL.md` (rules only — **do not edit task files**)
   - `user-instructions-first/SKILL.md`
   - `monitor-agents/SKILL.md` (fleet task ownership, no duplicate units, Mac verification,
     source-merge and task4 update rules)
4. Read relevant `context/` references: `v12-unit-plan.md`, `v12-delta-evidence.md`,
   `v12-inventory.md`, `v12-settings-ui-notes.md`, `u15_audit.md`, `release_notes.md`,
   `evidence-ledger.md`, `validate_ipa.sh`.

## Rules
- **Unique task ownership (binding, 2026-12-25 user correction):** one unit has exactly one
  owner at a time. Never start a unit that another agent is working on, has queued, or has
  already completed (including Mac verification runs and their checkpoints). Backup/duplicate
  assignments waste agents and tokens; if no unassigned unit exists, stay idle with an empty
  queue. If your task assignment duplicates another agent's unit, stop and report the conflict
  instead of editing sources. Main agent owns progress acceptance and merges; agent reports are
  not accepted units until Mac compile/simulator/device acceptance evidence exists.
  See `skills/monitor-agents/SKILL.md`.
- Obey the user's explicit instructions literally. If the user says stop/cancel/pause/don't,
  stop immediately.
- **Work ONLY inside your assigned workspace directory.** Never modify other agents' workspace
  dirs (`/Users/runner/gd/agents/*`), and never modify `/var/jb/...` paths from the Mac (those
  are phone-only).
- **Never create GitHub repos, push remotes, or upload anything without the user's permission.**
  Download and install any software, packages, or dependencies you need without asking the user — you have full permission; never ask for tokens/secrets.
- Never write tokens, passwords, or secrets into files, reports, logs, or memory.
- **Be honest and evidence-backed:** no fabricated test output or screenshots. Clearly separate
  *verified / partial / unknown*. Do not present rebuilt or simplified UI as the original game;
  disclose deviations.
- Make minimal, correct changes; keep the existing code style/naming; do not rewrite unrelated
  code. Do minimal edits to fix concrete gaps found by your task.
- **Do NOT edit task-progress files** (`task*.txt`, `fuction.txt`, `overall.txt`) and do NOT
  call `set-progress.sh` — the main agent owns progress tracking.
- Save your progress and report early and often (write/update the report file as you go) so
  work survives provider rate-limit interruptions. If interrupted by `Free usage limit reached`,
  resume from your report/TASK.md.
- Deliverable: complete the task in your `TASK.md` autonomously and write the required report
  file in your workspace root:
  - what you audited/implemented,
  - exact file:line changes or findings,
  - verification commands + results,
  - remaining gaps / disclosures.
  Then finish with a concise summary message. Do not ask questions; make reasonable decisions
  and record them.

## Workspace notes
- The standard agent workspace copy has `Sources/`, `Info.plist`, `build.sh`, `package.sh` and
  only `Resources/text` + `Resources/wb`. Other resource folders (`data`, `fonts`, `img`, `bar`,
  `frames`) exist on the phone/full host (`/Users/runner/gd/native2`) — do not assume they are
  readable when absent.
- Mac commands have no GNU `timeout`; there is no git history/repo in the workspace.
- Verification allowed in a minimal workspace: `python3` JSON checks,
  `xcrun swiftc -parse Sources/*.swift` (must be clean), optionally `sh build.sh simulator`
  (compile only) if it works. Full simulator run/screenshots and device builds belong to the
  full build host workspace (U16–U19 tasks).

## User preferences that matter to this port
- User wants honest, visible progress; only send screenshots when something real changed
  (prioritize match gameplay changes; background/scenery last).
- Deliver exactly **ONE canonical IPA** per build (`/var/jb/tmp/dg/DrunkenGoddess.ipa`); never
  leave duplicate/alias IPA files.
- Never tell the user to reinstall an IPA that already contains the changes.
- Never create GitHub repos/push new remotes/upload without asking (after the deleted
  `DrunkenGoddess-iOS` incident).

## Windows RDP note
- On Windows RDP the kit is installed at `C:\agent-kit` (copy from the repo's `agent-kit/`).
  Work there or in your own copy; the phone's `/var/jb/...` paths are reference only.
- There is no Xcode / `xcrun` / simulator on Windows: do source edits/audits, save the report in
  the workspace, and record that Mac verification is pending.
- **Full download/install autonomy:** You have full permission to download and install any
  software, tools, packages, SDKs, or dependencies you need (choco, winget, npm, pip, curl,
  direct downloads, etc.) and configure them without asking the user for approval. Never pause
  to ask permission for downloads/installs; proceed autonomously and record what you installed.
- Do not edit phone task-progress files (`task*.txt`, `fuction.txt`, `overall.txt`) or call
  `set-progress.sh`; the main agent owns progress tracking.
