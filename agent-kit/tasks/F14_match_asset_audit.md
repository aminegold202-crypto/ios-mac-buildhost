# Task F14 — Match asset/fallback integrity audit (post-20 follow-up, audit only)

- **Unit:** F14 (post-20 follow-up; does NOT change the task4 20-unit ledger and is never counted in X/20)
- **Agent role:** agent-3
- **Report file:** `F14_MATCH_ASSET_AUDIT.md` (workspace root)
- **Workspace:** `C:\agent-kit` (Windows RDP)
- **Ownership:** You own `F14` only. Audit/read-only: make **no source or resource edits**. Do not edit task/progress files or queue/current-task files. Do not assign/queue tasks. Match-only; settings parked.

## Goal
Verify match visuals/textures/animations in current main (`3a30e74`) resolve to real resources or an explicit safe fallback, so U17/E2E screenshots do not hide missing assets.

## Method
1. Record checked SHA/workspace base. Grep `Sources/MatchWorld.swift`, `MatchUI.swift`, `MatchCards.swift`, `MatchFlowUI.swift`, `Widgets.swift`, `Rules.swift`, `GameData.swift` (and other match-time sources) for asset/image/sequence names (`Res.shared.image`, `.picture(`, `.anim(`, `WBStore.shared.component`, `Resources/img/...`, `Seq.json` keys, T_/WB_/SYS_ string assets).
2. Check each distinct match asset name against `Resources/` where present (e.g. `Resources/img/<name>.png|jpg`, `Resources/wb/<component>.json`, `Resources/data/Seq.json`). If the workspace lacks full Resources, fetch the current public main/asset listing or state the limitation; never invent file presence.
3. For each missing asset record: source `file:line`, asset name, fallback in code (if any), visual/gameplay impact, and whether it is a pre-existing disclosure vs new gap. Distinguish harmless optional metadata from visible placeholders.
4. Summarize counts checked / present / missing-with-safe-fallback / missing-no-fallback.

## Constraints
- Windows only; runtime rendering/screenshots **PENDING MAC**. No source/resource edits.

## Deliverable
`F14_MATCH_ASSET_AUDIT.md`: SHA, method, missing-asset table, counts, top match-visible asset risks.
