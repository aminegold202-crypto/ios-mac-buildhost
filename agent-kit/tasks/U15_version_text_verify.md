# Task U15 — 1.2 version / text verification (Drunken Goddess native iPhone port v1.2)

- **Unit:** U15 (of 20; +5% of task4)
- **Agent role:** A15 / agent-1
- **Report file:** `U15_VERSION_TEXT_VERIFY.md` (workspace root)
- **Workspace type:** source copy (`Sources/`, `Resources/text`, `Resources/wb`, `Info.plist`)

First read `AGENTS.md`, `SESSION_CONTEXT.md`, the skills, and `context/v12-unit-plan.md` row 15,
`context/u15_audit.md`, `context/v12-delta-evidence.md`, `context/release_notes.md`.

## Goal
Verify and finish the v1.2 version/text unit using real evidence (no fabricated results):

1. Confirm `Sources/Flow.swift` title version uses the text table:
   `tree.setText("Version", sysT("SYS_VERSION_000"))` (the stale hardcoded `"Ver.1.0.0"` must be
   gone). If it is still hardcoded, apply exactly that minimal edit.
2. Verify `Info.plist` version (`CFBundleShortVersionString` = `1.0.2`, bundle id
   `com.pukey.drunkengoddessreflux`).
3. Validate all 17 text tables under `Resources/text/` with a real Python check script:
   - every table has 15 languages with `en` at index 1 and `zh-hant` at index 3 (case-insensitive);
   - `SYS_VERSION_000` is `Ver.1.0.2` in `System.json` (en + zh-hant);
   - count and report any empty/missing zh-Hant cells (expected 0; note the known truncated
     `Bar_Souls.json` if present in the workspace and report its actual size/state).
4. Verify zh-Hant 1.2 strings exist in the tables (see `context/u15_audit.md` for the audited
   keys). Record a short table of key → zh-Hant value from the actual JSON files.
5. Run syntax verification available in this workspace:
   - `xcrun swiftc -parse Sources/*.swift` if `xcrun` is available (Mac);
   - on Windows (no Xcode) use any available Swift toolchain if present, otherwise record that
     Swift parse and simulator verification are pending on Mac and list the exact Mac commands.
6. Document the exact simulator verification commands for the Mac verifier:
   ```sh
   xcrun simctl terminate booted com.pukey.drunkengoddessreflux
   xcrun simctl spawn booted defaults write com.pukey.drunkengoddessreflux dg.settings.lang -string zh-hant
   xcrun simctl launch booted com.pukey.drunkengoddessreflux
   ```
   Expected title: `Version` = `Ver.1.0.2`; buttons `新遊戲`, `繼續`, `設定`, `結束遊戲`;
   `©Alliance Arts Inc.`.

Do **not** touch U14 (GameMenu) or unrelated sources. Record in the report if only source/JSON
verification was possible in this workspace.

## Acceptance check (unit U15)
- Source line uses `sysT("SYS_VERSION_000")`; text-table checks pass with real outputs;
- `swiftc -parse` clean (or explicitly pending on Mac if no Swift toolchain here);
- `U15_VERSION_TEXT_VERIFY.md` contains commands, real outputs, file:line references, and the
  exact Mac simulator check steps.

## Verification
- Required: real command output pasted in the report; no placeholders, no invented screenshots.
- Save/update `U15_VERSION_TEXT_VERIFY.md` as you go so progress survives interruptions.


## Windows RDP execution note (2026-12-25)
Windows RDP hosts have no Xcode/simulator/`xcrun`. Do the source analysis/edits and all checks
that work on Windows (PowerShell/Python, text-table checks, Swift toolchain only if actually
present). Never fabricate `xcrun`/simulator output; mark Mac `swiftc -parse` and simulator checks
as **PENDING MAC** with exact commands for the Mac verifier.
