# Session context — Drunken Goddess native iPhone port (v1.2 update)

Snapshot as of **2026-12-26 16:10 UTC** (UE rewrite wave active; 20 agents at `#max`). Read this before starting your task.

## ACTIVE WAVE: 20-agent Unreal Engine 5.8 rewrite (2026-12-26, model `#max`)
- User directive (2026-12-26): rewrite the native port source into **Unreal Engine 5.8 C++ for iOS**, comparing every constant/formula/table/layout against the original game. The g31 path fix (unique per-agent workspace `C:\dg-w31-a<N>` = unique OpenCode project ID + fresh DB) resolved the earlier `provider.free-limit` 429s. The user then directed extending the fleet to **20 agents** (`agent-1`…`agent-20`), adding review/debug tasks, and switching all agents to model variant **`#max`**.
- Units **`UE01`–`UE27`** (task files `tasks/UE01_*.md`…`tasks/UE27_*.md`, catalogued in `quota-recovery.ps1` `TaskCatalog`). `AgentInitialTask` maps agents 1–13 → `UE01`–`UE13`, agents 14–18 → `UE21`–`UE25` (iOS build/config, data staging, debug hooks, static verification harness, asset registry) and agents 19–20 → `UE26`–`UE27` (independent integration/API review audit, debug hook/self-test readiness audit) as primary tasks. `AgentFollowupQueue` queues the remaining tasks as second tasks: agent-10→`UE14`, agent-2→`UE15`, agent-3→`UE16`, agent-11→`UE17`, agent-5→`UE18`, agent-12→`UE19`, agent-1→`UE20`.
- Each task rewrites its assigned slice of the 49 native `Sources/*.swift` files into UE C++ under `ue/Source/DrunkenGoddessUE/` (target files listed in the task) plus a `UE##_*.md` report in `C:\agent-kit`.
- Workspace layout on Windows: `C:\agent-kit\ue\` (UE 5.8.4 iOS skeleton from repo `ue/`, plus `README_UE_REWRITE.md` and `ORIGINAL_GAME_REFERENCE.md`), `Sources\` (native Swift reference — read-only in this wave), `Resources\data` (266 JSONs), `Resources\text` (17 tables), `Resources\wb` (99 screens), `reference\bar-json` (5 decoded original bar scene dumps), `context/*.md` evidence.
- Original-game comparison is mandatory in every report (`Swift file:line | UE file:line | original evidence file+key/value | match / fixed / disclosure`). `reference/reflux-player/**` is a third-party port and MUST NOT be opened or copied.
- Windows RDP has no Xcode/Swift/UE engine: static verification only; compile/UBT/simulator/device/visual parity is `PENDING MAC` / `PENDING UE BUILD`. Missing audio/movie/texture assets are `PENDING ASSET` (never fabricated).
- Wave switch mechanics: on the first run after this dispatch the watchdog sees no `ue13-high-2026-12-26-g31` marker in `.agent/task-wave.txt`, replaces the old task with the agent's UE primary unit (and seeds the follow-up queue for agents 1, 2, 3, 5, 10, 11, 12), forces a fresh `#max` OpenCode session, and prompts the new task. Agents 14–20 start with no marker and receive `UE21`–`UE27`. Later restores of the new checkpoint resume the UE task/session normally.
- G/H wave status remains history: 12/13 G packages + H02–H12 merged, G03 in progress, interim IPA delivered. `task2.txt` tracks this UE wave (not task4 X/20); `overall.txt` stays 45%.

## Project snapshot
- **Game:** Drunken Goddess Reflux (Alliance Arts) — native iOS port in Swift/UIKit/Metal.
- **Bundle:** `com.pukey.drunkengoddessreflux` · **Version** 1.0.2 (build 1) · minOS 16.0 ·
  arm64 device build · ad-hoc codesigned · packaged as unsigned `DrunkenGoddess.ipa` for
  TrollStore (iOS 16.5, iPhone SE2).
- **Phone source:** `/var/jb/tmp/goddess/native/` (reference only; not accessible from agents)
  - `Sources/*.swift` (22 files), `Info.plist`, `build.sh`, `package.sh`, `build_layout.py`,
    `Resources/{bar,data,fonts,frames,img,text,wb}`.
- **Canonical IPA (only one):** `/var/jb/tmp/dg/DrunkenGoddess.ipa` (last validated build for
  v1.2 update; U18/U19 evidence reports `U18_DEVICE_BUILD.md`, `U19_IPA_VALIDATION.md`).
- **Workflow repo:** `aminegold202-crypto/ios-mac-buildhost` (`main`). Active workflows:
  - `windows-rdp.yml` — Windows RDP agent runners `agent-1`…`agent-20` supported; 13 active in this wave (Tailscale access only,
    no VPN/proxy/public tunnels). Run name `windows-rdp agent-<n>`; inputs `agent`,
    `username`, `password`. Each run restores its `agent-<n>` checkpoint from release
    `agent-state`, starts the OpenCode service/watchdog, and publishes only addresses.
  - `agent.yml` — Mac (`macos-26-intel`) verification workflow for the full build workspace.
    One run per unit at a time; restores that unit agent's latest checkpoint on re-dispatch
    (`a15`=U15, `a16`=U16, `a17`=U17, `a03`=U13, `a18`=U18, `a19`=U19, `a20`=U20).
    Live Windows/Mac run state: `/var/jb/var/mobile/stats.txt` + memory `ACTIVE_TASK.md`.
- **Task ownership (binding 2026-12-25):** one unit has exactly one owner at a time — never
  assign/queue a unit another agent is working on, has queued, or has completed (including
  Mac verification runs). Idle agents stay idle with empty queues; no duplicate/backup units.
  See `skills/monitor-agents/SKILL.md`. Agents' source edits are merged into the phone source
  by the main agent (`Sources/` + repo `agent-kit/native/Sources`); Windows-only reports are
  static evidence, not accepted units until Mac compile/simulator/device evidence passes.
- **Agent workspace on Windows RDP:** `C:\agent-kit` (kit + staged `Sources/`, `Resources/text|wb|data`,
  `Info.plist`, `build.sh`, `package.sh`). Reports go in `C:\agent-kit\<REPORT>.md`.
- **OpenCode model:** `opencode/deepseek-v4.1-flash-free#max` (variant `#max` everywhere; all agents switched to max on 2026-12-26).
- **Progress files (main agent only):**
  - `/var/jb/var/mobile/task4.txt` = `80% - 16/20 units done (U1-U13,U15,U18,U19); U14,U16,U17,U20 pending` (main-agent state; not editable from agents)
  - `/var/jb/var/mobile/fuction.txt` = current +5% step sub-progress; `/var/jb/var/mobile/overall.txt` = 25% (untouched).

## Current work: v1.2 update — 20 units × 5% = 100%
Plan: `context/v12-unit-plan.md` (status column is stale for several rows — trust this section).
Original game v1.2 = 1.0.1 settings + pause menu/View Hand + 1.0.2 rules/text/version changes.

### DONE — 15/20 units (75%), accepted
- **U1** v1.2 delta evidence (hashes, Resource text/UI/Game parity, delta list) — `v12-delta-evidence.md`
- **U2** inventory mapping (WB screens/widgets + Rules/GameData/MatchWorld APIs) — `v12-inventory.md`
- **U3** baseline simulator build rc=0 (with WBView dynamic overlay/scoped helpers)
- **U4** Rules 1.0.2 `HardModifiers` (Astaquila ignores 50% on Strong, combo weight x2; normal unchanged) + `v12_rules_selftest` 13/13 PASS
- **U5** Settings model (16 DGSet slots, defaults/ranges, 7 resolutions, 15 languages, persistence/sanitize) + `v12_settings_selftest` 34/34 PASS
- **U6** WB_Setting UI (tabs Basic/Sound/Language, rows incl. SpecialScreenEffect/SearchFieldOfView/SearchMoveSpeed/LookSensitivity, Defaults/Decide/Back + dirty confirm)
- **U7** Settings applied to walk/bar/match (FOV, speed, look sensitivity/invert, special effects, etc.)
- **U8** Match foundation (real BattleView, BarStageView + MatchWorldView, WB_MainGame HUD, round setup from Rules `G`)
- **U9** Match hand/card widgets (`MatchCards.swift` + hand wiring in `MatchUI.swift`) — report `A01_NOTES.md`
- **U10** Match Trick-card effects (all 10 cards through `MatchUI.swift`/`Rules.swift`) — report `A02_CARD_EFFECTS.md`
- **U11** Match bottles/glass/drink/result — shots `u11b_*`, `u11c_*`, `u11e_res.png`
- **U12** FamRule deception UI + 1.0.1 View Hand — shots `u12*`
- **U13** Match round end/growth/result — report `A03_ROUND_END.md`; source edits applied to phone
  (`Rules.swift` sync_progress, `MatchUI.swift` growth guards)
- **U18** Device build + package + fetch — report `U18_DEVICE_BUILD.md`
- **U19** IPA validation — report `U19_IPA_VALIDATION.md`

### PENDING / NOT ACCEPTED — 5 units (25%)
- **U14** 1.0.1 Game menu / `WB_GameMenu` pause overlay on Drunken Deception — target
  `A04_GAMEMENU.md`. Partial fields exist in `MatchUI.swift`; `gameMenuOpen()` is still a stub
  and needs full implementation/pause/resume/Back/Settings/Title confirm.
- **U15** 1.2 version/text verification — target `U15_VERSION_TEXT_VERIFY.md`. Audit found only
  `Flow.swift:362` hardcoded `"Ver.1.0.0"` → `sysT("SYS_VERSION_000")`; edit applied on phone,
  needs verification. zh-Hant tables already complete.
- **U16** Simulator verification I — settings + 1.0.1 options — target `U16_SIM_SETTINGS_VERIFY.md`.
  Requires real Mac simulator evidence (Windows agents can only static-audit/prepare commands).
- **U17** Simulator verification II — match end-to-end — target `U17_SIM_MATCH_E2E.md`.
  Requires real Mac simulator evidence (Windows agents can only static-audit/prepare commands).
- **U20** Final audit + delivery — update ledger/status/memory, confirm task4 % == accepted
  units, final IPA check. Main agent owns final acceptance.

Note: U15/U16 were previously marked done by mistake and task4 was corrected from 85% to 75%.
Never claim simulator/xcrun evidence from a Windows host; mark it **PENDING MAC**.

## Known gaps / disclosures (carry forward, don't regress)
- Intro 3D corridor/bar/glass scenes are sampled movie frames / stand-ins / a custom Metal
  approximation — not the original UE rendering; partial lighting match.
- Ambience/lighting fidelity partial (EV right pillar lower half dark, floor tiles brighter,
  MG backlight panels slightly uniform).
- Missing original assets/subs: `T2DArray_Choise_*` hands, `M_UI_BurnFireField`,
  `MI_Boot_Fam_ChromaKey`, `MP_MainGame_Runskill`/`DG_Pick` WB JSON, `T_Num_10`.
- `FamTrickHelp` overlay not visible (known gap from U12); `FamRule rule_change()==false`
  branch simplified.
- Match board rebuilt from real WB widgets + `Rules.swift`; original 3D board effects/liquid/glow
  approximated; simplified sub-scenes disclosed.
- `Resources/text/Bar_Souls.json` truncated at 152,064 bytes mid-row
  `SOULS_COMMON_REJECTION01_010`.
- Out of scope for this port: multiplayer/network, Search 3D scenes, Win11 Smart App Control.

## Environment & conventions
- Phone (main agent): jailbroken iPhone SE2, iOS 16.5; Python 3.9, Node 26, clang-16, ldid,
  otool, `gh` authenticated as `aminegold202-crypto`. Never print tokens; never build on phone.
- Windows RDP agents: no Xcode/simulator/`xcrun`. You may download/install tools freely without
  asking. Keep edits minimal and evidence-backed; save the report incrementally.
- Phone paths (`/var/jb/...`) are reference names only from agents; do not try to write them.
- Main agent updates progress via
  `/var/jb/var/mobile/.local/share/opencode/files/scripts/set-progress.sh`; agents must not touch
  task files or call the progress script.

## Raw references in `context/`
- `v12-unit-plan.md` — 20-unit plan with acceptance checks/evidence (status rows partially stale)
- `status.md` — full project history (Dec 21–25)
- `evidence-ledger.md` — fidelity evidence ledger (verified/partial/unknown)
- `agent-orchestration.md` — no-VPN fleet workflow (18 active agents agent-1..18, #max, checkpoints)
- `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md` — 20-agent UE 5.8 rewrite contract (27 tasks `UE01`–`UE27`) and original-game data map
- `v12-delta-evidence.md`, `v12-inventory.md`, `v12-settings-ui-notes.md`, `u15_audit.md`
- `release_notes.md` — earlier public release notes (stale)
- `validate_ipa.sh` — IPA validator used for U19
