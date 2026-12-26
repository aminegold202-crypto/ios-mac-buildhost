# Task H10 — G14 platform/input: remote `/touch` bridge root-cause + lifecycle audit (follow-up)

- **Unit:** H10 (overall-fidelity follow-up; NOT a G package, NOT part of v1.2 20-unit / F ledger; never count in task4 X/20)
- **Owner:** agent-10 (G14 owner). **Report file:** `H10_G14_TOUCH_BRIDGE.md` (workspace root)
- **Canonical base:** main `ccb606a` — G01–G14 merged EXCEPT G03. Your workspace Sources were refreshed to `ccb606a`; ignore any older snapshot in old reports.

## Scope (edit only these files)
`Sources/Flow.swift` — `dgRemoteTouch`/remote-touch bridge area ONLY; `Sources/DGControl.swift`; `Sources/WBView.swift` — remote-touch methods + touch coordinate handling ONLY; `Sources/PlatformLifecycle.swift` (only if concrete lifecycle hook bug).
Read-only: everything else (report exact patches for other files).

## Goals
1. **Root-cause wave-2 `/touch` partial:** Mac simulator wave 2 showed focus hover fired, but button presses (e.g. Lock In) and search camera drags were not confirmed. Audit the full chain: `DGControlServer` `/touch` parse → `StageVC.dgRemoteTouch` (stage 1920×1080 bounds, `viewDidLayoutSubviews` scale transform) → `stage.hitTest(sp)` / coordinate conversion → `DGRemoteTouchable` conformance (WBTreeView, TouchCatcher, SearchStageView, others) → `beginTouch/moveTouch/endTouch`. Check coordinate spaces: `hitTest` expects receiver coords; `convert(_:from:)` correctness; remote id tracking; `modalScope`; `isUserInteractionEnabled`.
2. **Observability + fix:** add rate-limited `dgLog` lines on remote touch began/moved/ended with hit class/name (or "no hit"), fix the bridge so taps and drags reach handlers reliably; ensure `remoteTouches` cleared on suspend/background and `#if targetEnvironment(simulator)` guard around `DGControlServer`/controls remains intact (device build must exclude it).
3. **Lifecycle check:** verify PlatformLifecycle suspend/resume hooks still swallow deferred Flow timers once and G06 `g06SaveSystemInstall`/G05 reset paths aren't double-registered.
4. **Deliverable:** `H10_G14_TOUCH_BRIDGE.md`: root cause (`file:line`), fixes made, static checks, exact Mac wave-4 `/touch` verification commands (button press Lock In, search drag pose log, menu tap), residual limitations.

## Rules / verification
- Work only in `C:\agent-kit`; never touch `.agent/queue.json`, `.agent/current-task.json`, task-progress files (`task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`); no GitHub repos/push/uploads; no secrets.
- Windows has no Swift/Xcode: static checks only; mark compile/simulator checks **PENDING MAC**.
- Minimal evidence-backed edits only. Save report early/often; finish with a concise summary.
