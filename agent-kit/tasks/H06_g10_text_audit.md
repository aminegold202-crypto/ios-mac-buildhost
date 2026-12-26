# Task H06 — G10 localization: audit new G04/G05/G06/G11 screen strings (follow-up)

- **Unit:** H06 (overall-fidelity follow-up; NOT a G package, NOT part of v1.2 20-unit / F ledger; never count in task4 X/20)
- **Owner:** agent-6 (G10 owner). **Report file:** `H06_G10_TEXT_AUDIT.md` (workspace root)
- **Canonical base:** main `ccb606a` — G01–G14 merged EXCEPT G03. Your workspace Sources were refreshed to `ccb606a`; ignore any older snapshot in old reports.

## Scope (edit only for wrong/missing text lookups)
Read all Sources. Edit `Sources/Localization.swift` and minimal text-lookup fixes inside new G04/G05/G06/G11 files (`EventScene.swift`, `EndingScene.swift`, `CreditsScene.swift`, `ChoiceUI.swift`, `DialogueUI.swift`, `HelpUI.swift`, `ItemRewardUI.swift`, `RewardAcceptUI.swift`, `SearchHudUI.swift`, `SoulResultUI.swift`, `TipsUI.swift`, `ToastUI.swift`, `TrickListUI.swift`, `FrontEnd.swift`, `SettingsUI.swift`) ONLY for `uiT`/text-table key usage; no layout/flow/logic edits.

## Goals
1. **String audit:** for the newly merged G04/G05/G06/G11 UI paths, list every user-visible string literal (`Text=`, `setText`, hardcoded labels, fallback text) and verify it comes from the shipped text tables via `uiT`/`TextDB` with an existing key. Flag raw keys, hardcoded English not backed by evidence, and text-table keys missing from `Resources/text/Text.json` (or reference text data available in workspace). Do not invent localized strings — record missing keys as PENDING.
2. **Typography/language:** confirm new screens respect current language switching (`TextDB.shared.setLanguage` / `uiT`) and the G10 typography rules (font size/spacing overrides where evidenced); check debug-only sample strings (e.g. `G06RewardAcceptController` debug `rewardaccept` sample) are clearly debug-only and never used in real flow.
3. **Fix** only concrete lookup/key defects in scope where the evidence gives the exact correct key; otherwise report.
4. **Deliverable:** `H06_G10_TEXT_AUDIT.md`: findings table (`file:line`, string/key, evidence, status), fixes made, static checks, Mac wave-4 text checklist.

## Rules / verification
- Work only in `C:\agent-kit`; never touch `.agent/queue.json`, `.agent/current-task.json`, task-progress files (`task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`); no GitHub repos/push/uploads; no secrets.
- Windows has no Swift/Xcode: static checks only; mark compile/simulator checks **PENDING MAC**.
- Minimal evidence-backed edits only. Save report early/often; finish with a concise summary.
