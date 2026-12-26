Agent 9 — Unit G09: Overall-fidelity Mac verification wave 1 (Drunken Goddess native iPhone port)

You are Agent 9 on the FULL macOS build runner with Xcode, iOS Simulator and the complete
Resources/ tree from the build cache. This is a fresh dedicated workspace (`a21`, no old
checkpoint): the workspace `Sources/` is the current merged `main` overlay and is authoritative.
Do NOT rely on any phone `/var/jb/...` paths (not mounted here).

Before doing anything, read in this order:
1. AGENTS.md (rules)
2. SESSION_CONTEXT.md
3. Your task file: tasks/G09_verification_delivery.md (TASK.md)
4. Skills: faithful-reconstruction, ios-port-playbook, session-continuity, task-progress (rules only), user-instructions-first

Your task in short: the repo main now contains 7 accepted overall-fidelity packages merged
together (G01 audio engine, G02 search 3D scene, G07 match asset fidelity, G08 intro/bar 3D,
G10 text/localization, G13 match HUD 2D, G14 platform/input/lifecycle). Run real Mac compile
and simulator verification for these merged sources, capture real screenshots/logs, and write
`G09_VERIFICATION_DELIVERY.md`.

Required verification (prioritize in this order; ~50 min total budget):
1. COMPILE: `xcrun swiftc -parse Sources/*.swift` rc=0. Then `sh build.sh simulator` rc=0.
   If there are concrete compile errors or crashes caused by the merge, make minimal fixes in
   `Sources/` (keep existing style), record exact file:line, rebuild, re-verify. If time allows,
   also run `sh build.sh device build/device_check` rc=0 (compile-only check; it codesigns ad-hoc).
2. SIMULATOR LAUNCH: boot an available iPhone simulator (`xcrun simctl list devices available`),
   install the simulator .app, launch with `DG_LOG`/`DG_SCREEN` etc. Inspect Sources for the
   actual supported debug env hooks (`grep -n 'DG_' Sources/*.swift`), and capture screenshots
   with `xcrun simctl io booted screenshot <file>.png` (or Simulator.app equivalents). Confirm
   the app launches and renders without crashing.
3. G13 MATCH HUD + G07 MATCH FLOW: reach a live match via the existing debug hooks/scripts
   (year-2026 hooks such as `DG_TESTTAP`, `DG_INSTANT`, `DG_PICK`, etc. — inspect Sources),
   verify the match HUD renders real widgets (round/level/coin/life, hand cards, skill bar,
   help panel), no black/blank/stale overlay. **Save a clear in-match gameplay screenshot at
   the workspace root** (plus any others) so the artifact includes the match photo.
   Exercise the G07 flow where reachable: bottle tray + pick glass, film controller
   (`MatchFilmController`), RunSkill widget show/hide/skip; check dg.log for errors.
4. G08 INTRO/BAR 3D: capture bar/intro stage screenshots; verify Metal pipelines compile at
   runtime (no blank screen/shader failure), select-glass stage runs WallGlow curve, bottle wall
   cards render. Save before/after/select-stage screenshots.
5. G02 SEARCH SCENE: enter search mode, verify the Metal search scene renders (not the
   status/error label), walk/look and capture 2+ screenshots; check no crash/log errors.
6. G10 LOCALIZATION: launch/title/settings screenshots; verify text tables load real localized
   strings (no raw keys / blank labels); check log.
7. G14 PLATFORM/INPUT/LIFECYCLE: verify launch + background/resign + resume (simctl terminate/
   launch or Home event) without crash; confirm DGControlServer remains simulator-only via the
   `#if targetEnvironment(simulator)` guard (static check on device build); record results.
8. G01 AUDIO: verify AVAudioSession/AudioEngine initialization does not crash; SE/BGM calls are
   safe no-ops when the original audio binaries are absent. Audio binaries are PENDING ASSET —
   do not fake them; record that honestly.

Deliverable: write `G09_VERIFICATION_DELIVERY.md` in the workspace root containing:
- environment (host macOS/Xcode, simulator device+iOS, date, commit note)
- exact commands + results (`swiftc -parse` rc, `build.sh simulator` rc, device build rc)
- per-package checklist for G01, G02, G07, G08, G10, G13, G14 marked PASS / FAIL / PENDING MAC
  / PENDING ASSET with log lines and screenshot filenames as evidence
- any fixes made (file:line) + re-verification evidence
- remaining gaps; separate verified / partial / unknown strictly; never claim unrun tests.
- Keep key screenshots (match gameplay at least) directly in the workspace root; collect_result
  copies up to 40 PNG/JPG files <=5 MB each from workspace root and one level of subdirectories.

Rules recap: work only inside this workspace; never touch other agents' dirs or phone /var/jb
paths; do NOT edit task-progress files (task*.txt, fuction.txt, overall.txt) or call
set-progress.sh; never create GitHub repos, push remotes, or upload anything; never write
tokens/secrets to files; be honest and evidence-backed. Save/update the report as you go.
Finish with a concise summary message.
