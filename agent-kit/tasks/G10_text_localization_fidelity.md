# Task G10 — Text/localization fidelity + typography lookup (overall-faithful package)

- **Unit:** G10 (overall-fidelity package; NOT part of the v1.2 20-unit / F-series ledger; never count in task4 X/20)
- **Agent role:** coding agent on Windows RDP (`C:\agent-kit`, no Xcode/simulator/device)
- **Report file:** `G10_TEXT_LOCALIZATION_FIDELITY.md` (workspace root)
- **Ownership:** You own G10 only. Do NOT touch task*.txt, fuction.txt, overall.txt, set-progress.sh, queue/current-task files; do not assign/queue units. Do not rewrite gameplay logic or screens owned by G01–G08/G11–G14; keep edits scoped to text lookup/formatting and minimal call-site swaps.

## Goal
Replace hardcoded/invented/placeholder strings and missing text keys with the original game's text tables, so every visible line (title/menus, dialogue, event/comic lines, match HUD labels, reward/result messages, settings, help/tutorial, buttons) comes from evidenced data with correct formatting and typography. Close the gaps found by the F10 text key audit.

## Reference material (workspace)
- Data/text: `Resources/text/*.json` (`BarTalk.json`, `Bar_Femme.json`, `Bar_Souls.json`, `Battle.json`, `DEMO.json`, `Drink.json`, `EndingCall.json`, `Event.json`, `FamRule.json`, `Help.json`, etc.), `Resources/data/Scripts.json` (text id fields), `Resources/data/Game/**` localize text tables (`DA_LocalizeTextData*`, `DT_*` where present), `reference/resources-manifest.txt`.
- Reference: `reference/reflux-player/Player/Source/DrunkenGoddess/` (`DGLua.cpp/.h`, `DGScript.cpp/.h`, `DGData.cpp/.h`, `DGScreen.cpp/.h`, `DGUI.cpp/.h`, `DGMenus.cpp/.h`, `DGMatchUI.cpp/.h`, `DGPublic.cpp`, `DGRules.cpp`), F-series reports present in workspace (`F10_TEXT_KEY_AUDIT.md` if present, `F05`, `F07`, `F09`), `context/status.md`, `context/evidence-ledger.md`, `context/v12-inventory.md`.
- Current port: `Sources/WBView.swift`, `Widgets.swift`, `Flow.swift`, `MatchUI.swift`, `MatchFlowUI.swift`, `SettingsUI.swift`, `WB.swift`, `GameData.swift`, `Anim.swift` (all hardcoded string literals, key lookups, font sizes, text layout/measure/truncation).

## Method
1. Audit all user-visible strings in `Sources/*.swift` (`grep` literals + `text(`/`String`/label APIs) against `Resources/text/*.json` and Scripts/data text keys. Build a table: string site (`file:line`), current literal, original key/table/line evidence or "no evidence (must keep verified legacy string / disclose)", status (ok/mismatch/missing/hardcoded).
2. Document the original text resolution + formatting rules from C++/data: key lookup, placeholders/substitutions (e.g. `{0}`/`%s`/name substitution), per-locale table selection, line-break/wrapping, font assignment, size/color/alignment, fallback rules, story-text typewriter expectations (do not break existing StoryText behavior).
3. Implement `Sources/Localization.swift` (or similar) as the single text table loader/lookup + formatter using real bundled JSON/data; add helper APIs usable by all views. Replace hardcoded strings at evidenced sites with table lookups (keep exact current behavior where text was already verified; avoid mass reformatting unrelated code). Fix any key/value mismatches or wrong text found.
4. Typography/layout audit: verify font face/size/color/alignment/line-break/truncation of major text widgets against WB JSON + original UI data (title, menu buttons, dialogue, event/comic, choice, match HUD, result/reward, settings/help); fix concrete deviations in shared text drawing/measure code or call sites.
5. Do not invent text for missing keys: keep current evidenced text or display the real key/empty per original fallback and list under PENDING TEXT/ASSET. Static checks on Windows only: Swift delimiter/syntax review, JSON validation, grep proofs. Mark `xcrun swiftc -parse`, simulator build/screenshots as **PENDING MAC**.

## Deliverables
- New localization source file(s) + minimal call-site edits + `G10_TEXT_LOCALIZATION_FIDELITY.md` updated early/often: audit table (`file:line`, key, evidence), resolution rules, files changed (`file:line`), static checks, PENDING MAC checklist/screenshots, PENDING TEXT/ASSET list, disclosures.
- Finish with a concise summary.
