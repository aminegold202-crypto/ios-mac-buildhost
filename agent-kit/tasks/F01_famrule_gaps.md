# Task F01 — FamRule disclosure closure (post-20 follow-up; not counted in X/20)

- **Unit:** F01 (post-20 polish; does NOT change task4 20-unit ledger)
- **Agent role:** agent-1
- **Report file:** `F01_FAMRULE_GAPS.md` (workspace root)
- **Workspace:** full Windows source copy `C:\agent-kit`; no Xcode (mark Mac items PENDING MAC).

## Context
Accepted U12 (FamRule deception UI) disclosed two remaining gaps:
1. `FamTrickHelp` overlay is logged but not visibly shown (`MatchUI.swift` around the `WB_MainGame_FamTrickHelpDialog` branch).
2. The `rule_change()==false` branch is simplified / missing in the choice flow.

U14 (`WB_GameMenu`), U16/U17 Mac runs are owned elsewhere. Do **not** touch U14 game-menu code, do not edit task progress files, do not assign/queue units.

## Goal
Implement the smallest evidence-backed fixes for those two disclosures using real resources and existing code patterns:
- Inspect `Sources/MatchUI.swift` FamRule suggestion/choice/help methods, `Sources/Rules.swift` `rule_change` path, and real widget JSON under `Resources/wb/` (`WB_MainGame_FamTrickHelpDialog.json`, `WB_Choise*.json`, `WB_Common_*.json`) plus text tables and context/dumps already present in this workspace.
- Make the help dialog actually visible/interactive via its real WB widget/component nodes (correct `show`/`setText`/`onClick`/focus/touch handling) and close back to the suggestion/choice state; explain exact evidence if the original node contract differs.
- Implement the real `rule_change()==false` behavior in the UI flow (confirm cost/coin failure branch) as far as source evidence allows; do not invent reference behavior — if truth is unavailable, state exact unknown and why.

## Constraints
- Minimal edits only; no unrelated systems; no edits to U14 game-menu functions.
- Run static checks available on Windows (delimiter/syntax scan, WB node-name validation, text-key scan, diff) and clearly mark all Mac `xcrun swiftc -parse` / simulator checks **PENDING MAC**. Never fabricate Mac output.
- Report file `F01_FAMRULE_GAPS.md` must include: exact file:line changes + rationale, reference evidence, verification commands/results, remaining gaps/disclosures, and a final summary. Save it early and update as you go.
