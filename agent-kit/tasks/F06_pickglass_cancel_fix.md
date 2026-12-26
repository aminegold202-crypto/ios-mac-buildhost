# Task F06 — MatchUI pickGlass non-cancellable outside-tap fix (post-20 follow-up)

- **Unit:** F06 (post-20 follow-up; does NOT change the task4 20-unit ledger and is never counted in X/20)
- **Agent role:** agent-4
- **Report file:** `F06_PICKGLASS_CANCEL_FIX.md` (workspace root)
- **Workspace:** `C:\agent-kit` (Windows RDP; no Xcode/simulator — mark all Mac checks PENDING MAC)
- **Ownership:** You own `F06` only. Do not touch U14/U16/U17/U20, do not edit any task/progress files (`task*.txt`, `fuction.txt`, `overall.txt`), do not call `set-progress.sh`, and do not assign/queue units.

## Context (from completed F04 report §2.2)
F04 disclosed an unpatched concrete bug in `Sources/MatchUI.swift`:
- `pickGlass` always installs a full-screen `TouchCatcher`; `pickGlassTap` calls `pickGlassFinish(-1)` when a tap lands outside any allowed glass even when `cancel == false`.
- In the drink-pick call with `cancel: false`, the completion handles `at < 0` by calling `drinkPickedDone()`, so an outside tap can end/skip the drink pick instead of being ignored.

## Goal
Implement the smallest evidence-backed fix in `Sources/MatchUI.swift` so that:
1. When `cancel == false`, an outside tap (`pickGlassTap` resulting in `-1`) is ignored (pick stays open, no `pickGlassFinish(-1)`/`drinkPickedDone`).
2. When `cancel == true`, outside-tap / Back / cancel still finishes with `-1` and preserves existing cancellation behavior.
3. A valid allowed-glass tap still selects/picks as before.
Do not touch the U14 game-menu functions or other unrelated code. Match the existing code style and JS/port conventions.

If the workspace snapshot is stale vs repo `main`, work in the existing workspace `Sources/MatchUI.swift` but report the exact line-based patch and note that it may need rebasing against current `main` (U14 added ~220 lines). Do not replace the whole file.

## Verification (static only on Windows; no Mac fabrication)
- Add/run a small Python static check (lexer/delimiter + branch assertions) or document exact diff lines.
- Report `PENDING MAC`: `xcrun swiftc -parse Sources/*.swift`, simulator scenario (drink-pick `cancel:false`: outside tap stays in pick; allowed glass tap picks; cancellable pick Back/cancel returns -1), screenshots/logs.

## Deliverable
Write `F06_PICKGLASS_CANCEL_FIX.md` with: status, exact `file:line` changes + unified diff vs `native/Sources/MatchUI.swift`, why the change is minimal/correct, static check results, and remaining `PENDING MAC` disclosures.
