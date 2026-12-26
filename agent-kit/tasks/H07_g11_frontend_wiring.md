# Task H07 — G11 front-end: title/menu/gallery wiring audit after G05/G06 merge (follow-up)

- **Unit:** H07 (overall-fidelity follow-up; NOT a G package, NOT part of v1.2 20-unit / F ledger; never count in task4 X/20)
- **Owner:** agent-7 (G11 owner). **Report file:** `H07_G11_FRONTEND_WIRING.md` (workspace root)
- **Canonical base:** main `ccb606a` — G01–G14 merged EXCEPT G03. Your workspace Sources were refreshed to `ccb606a`; ignore any older snapshot in old reports.

## Scope (edit only these files)
`Sources/FrontEnd.swift`, `Sources/SettingsUI.swift` (navigation/back wiring only).
Read-only: `Flow.swift`, `EndingScene.swift`, `CreditsScene.swift`, `ChoiceUI.swift`, G06 UI files. If a fix belongs in read-only files, report the exact patch.

## Goals
1. **Button/handler matrix:** for title + difficulty + language + settings + gallery/comics/CG screens, enumerate every clickable WB widget and confirm a handler is wired on current main after G05 (`Button_Credits` → `titleCreditsPressed`, ending gallery) and G06 (`presentConfirm` changes, `titleconfirm` debug, continue logs). Fix any missing/broken handler in scope.
2. **Confirm dialog behavior:** check `presentConfirm` (G06 `onBackSwipe`, answered guard, onYes/onNo single-shot) against existing callers (quit, delete save, new game overwrite, title confirm) for double-callbacks or dead buttons; confirm settings back/return-to-title paths, difficulty→title, language→boot/title.
3. **Gallery/comics screens:** verify gallery/ending-gallery entries and navigation/back still resolve after G05 `EndingGalleryStore`/`progressionUnlockedEndings` additions; list what is only statically verifiable vs PENDING MAC.
4. **Deliverable:** `H07_G11_FRONTEND_WIRING.md`: wiring matrix (`widget → handler → file:line`), fixes (`file:line` + why), static checks, Mac wave-4 click-through checklist.

## Rules / verification
- Work only in `C:\agent-kit`; never touch `.agent/queue.json`, `.agent/current-task.json`, task-progress files (`task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`); no GitHub repos/push/uploads; no secrets.
- Windows has no Swift/Xcode: static checks only; mark compile/simulator checks **PENDING MAC**.
- Minimal evidence-backed edits only. Save report early/often; finish with a concise summary.
