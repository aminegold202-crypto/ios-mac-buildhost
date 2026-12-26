# Task G12 — Progression mechanics fidelity: difficulty, alcohol band, challenge, rewards, cross-match growth (overall-faithful package)

- **Unit:** G12 (overall-fidelity package; NOT part of the v1.2 20-unit / F-series ledger; never count in task4 X/20)
- **Agent role:** coding agent on Windows RDP (`C:\agent-kit`, no Xcode/simulator/device)
- **Report file:** `G12_PROGRESSION_MECHANICS.md` (workspace root)
- **Ownership:** You own G12 only. Do NOT touch task*.txt, fuction.txt, overall.txt, set-progress.sh, queue/current-task files; do not assign/queue units. Do not rewrite accepted U17 single-match rule math; G07 owns match/asset residue + `rule_change()==false`; G04 owns event runtime; G06 owns save/continue serialization and meta screens. Coordinate via documented hooks/additive files.

## Goal
Implement/verify the original game's cross-match and meta progression mechanics beyond the single accepted match loop: difficulty effects, alcohol band/BGM thresholds, challenge level gating/rules, level/chapter progression, reward/deck/card unlock tables, Fam growth/evolution/tricks/souls accumulation and caps, and any RNG/state tables evidenced in data that are currently simplified or missing.

## Reference material (workspace)
- Reference: `reference/reflux-player/Player/Source/DrunkenGoddess/DGRules.cpp/.h`, `DGMatch.cpp/.h`, `DGData.cpp/.h`, `DGScript.cpp/.h`, `DGLua.cpp/.h`, `DGMenus.cpp/.h`, `DGMatchUI.cpp/.h`, `DGPublic.cpp`.
- Data: `Resources/data/Scripts.json` (challenge/level/reward scripts), `Seq.json`, `Resources/data/Game/Gameplay/MainGame/**` (Level, Deck, Soul, Tips, KeyItem, Rules, Other), `Resources/data/Game/EventScript/**`, `Resources/data/AuraPoints.json`, `Resources/data/FamAnim.json`, `reference/resources-manifest.txt`, F-series reports present in workspace (`F01_FAMRULE_GAPS.md`, `F11_MATCH_RULES_EFFECTS_AUDIT.md`, etc.).
- Current port: `Sources/Rules.swift`, `Flow.swift` (flow units/level transitions), `MatchUI.swift` (growth/result/ending bits), `MatchFlowUI.swift`, `GameData.swift`, `MatchCards.swift`, `MatchWorld.swift`, `Settings.swift` (difficulty/search settings).

## Method
1. Produce an evidence matrix from C++ + data for each progression subsystem: original rule/values (`file:line`), current Swift implementation (`file:line`), status (faithful / simplified / missing / wrong), concrete gaps.
2. Implement missing/wrong mechanics as additive `Sources/Progression*.swift` (or tightly scoped helpers) driven by real data tables; wire minimal hooks at existing logical sites. Cover: difficulty modifiers, alcohol band thresholds and `BattleBGMByAlcohol`/BGM selection data hooks, challenge level unlock/gating and win conditions, reward/coin/soul/tip/card/deck unlock rules, Fam growth/level/evolution/trick learning across matches (beyond accepted round-end growth), caps and edge cases (max level, lives 0, repeat wins/losses).
3. Keep deterministic debug hooks (`DG_*`) and accepted U17 behavior intact. Where behavior depends on assets/save state owned by G06, expose explicit APIs/state fields and document integration; do not duplicate serialization logic.
4. Any rule that cannot be derived from evidence must be left unchanged and disclosed as **UNKNOWN/PENDING EVIDENCE** — never invent numbers. Static checks on Windows only; mark `xcrun swiftc -parse`, simulator build/E2E as **PENDING MAC**.

## Deliverables
- New source files + minimal hooks + `G12_PROGRESSION_MECHANICS.md` updated early/often: subsystem evidence/status matrix, files changed (`file:line`), static checks, PENDING MAC test cases (difficulty/band/challenge/reward/growth), unknowns/disclosures.
- Finish with a concise summary.
