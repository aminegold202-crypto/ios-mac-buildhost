# Task G09 — Overall-fidelity Mac verification + canonical delivery track

- **Unit:** G09 (overall-fidelity verification/delivery track; NOT part of the v1.2 20-unit / F-series ledger; never count in task4 X/20)
- **Owner:** main agent + Mac build runs (this spec is guidance for the verification/delivery agent; do not queue to Windows RDP unless asked to prepare test scripts only)
- **Report file:** `G09_VERIFICATION_DELIVERY.md`

## Goal
Verify merged G01–G08 work in combined Mac simulator/device runs and deliver a single canonical rebuilt IPA with updated evidence/memory.

## Method
1. Before each Mac verification wave: confirm `main` includes merged source from accepted G reports; `git status` clean on phone; sync `/var/jb/tmp/goddess/native/Sources` + `Resources` as needed; record commit SHA.
2. Mac combined run(s) on `macos-26-intel` (`agent.yml`, a20 workspace or dedicated agent dir):
   - `xcrun swiftc -parse Sources/*.swift` rc=0; `sh build.sh simulator` rc=0.
   - Screenshots/logs per package: G01 audio playback logs/volume behavior; G02/G03 search scene walk/interact/UI/rules E2E + loop into next match; G04 opening/post-match/challenge/ending scripts; G05 ending + staff roll + Credits + unlock persistence; G06 meta screens (TrickList/TipsList/SoulResult/ItemGet/etc.) + save/continue relaunch; G07 match asset/VFX gaps + `rule_change()==false`; G08 intro/bar before/after visual shots vs reference.
   - `sh build.sh device` rc=0; `package.sh DrunkenGoddess.ipa`; validate bundle/version/arm64/ad-hoc; record size+sha256.
3. Phone delivery: fetch candidate to `/var/jb/tmp/dg/DrunkenGoddess.ipa` (single canonical IPA), `unzip -t`, `validate_ipa.sh` PASS, update `task*.txt`/`status.md`/`evidence-ledger.md`/`overall-faithful-plan.md`, call `set-progress.sh overall` only at real fidelity milestones.
4. Disclose anything not verified/remaining; no fabricated output. Keep one IPA under `/var/jb/tmp/dg/`.
