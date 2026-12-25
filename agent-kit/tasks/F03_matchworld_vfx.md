# Task F03 — MatchWorld Special Effects gating (post-20 follow-up; not counted in X/20)

- **Unit:** F03 (post-20 polish; does NOT change task4 20-unit ledger)
- **Agent role:** agent-3
- **Report file:** `F03_MATCHWORLD_VFX.md` (workspace root)
- **Workspace:** full Windows source copy `C:\agent-kit`; no Xcode (mark Mac items PENDING MAC).

## Context
U16 Settings verification disclosed: `Settings.shared.specialEffect` currently gates only the bar/match scene post-processing (`BarRenderer`), not `MatchWorldView` sprite/card VFX (`spawnEffect`, `openGlass*)`. U14/U17 Mac verification is owned elsewhere; keep edits scoped to `Sources/MatchWorld.swift` if possible. If gating requires call-site changes in `Sources/MatchUI.swift`, make only the minimal loop-safe call-site edits and clearly separate them; do not touch U14 game-menu methods.

## Goal
Implement evidence-backed Special Effects OFF gating for match-world visual effects:
- Inspect `Sources/MatchWorld.swift` (`spawnEffect`, bottle/glass glow, smoke/fire/lightning effect layers, `openGlass`-related helpers) and `Sources/Settings.swift` `specialEffect`.
- When `Settings.shared.specialEffect == false`, suppress non-essential decorative VFX (particles/glow/overlay animations) while keeping gameplay-critical state feedback/readability intact; preserve default ON behavior exactly.
- Verify static grep coverage so no hidden default/forgotten path bypasses the toggle; document what is gated vs intentionally kept.

## Constraints
- Minimal edits, no rule math/UI layout/menu changes, no task progress files, no duplicate unit assignments.
- Static checks only on Windows (syntax delimiter scan, diff, symbol grep); mark Mac compile/simulator verification **PENDING MAC**; never fabricate Mac output.
- Write `F03_MATCHWORLD_VFX.md`: exact file:line changes + rationale, behavior table ON/OFF, static verification results, remaining gaps, final summary. Save early and update as you go.
