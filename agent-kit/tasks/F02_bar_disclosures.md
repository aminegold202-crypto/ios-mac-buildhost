# Task F02 — Bar / Souls asset + disclosure closure (post-20 follow-up; not counted in X/20)

- **Unit:** F02 (post-20 polish; does NOT change task4 20-unit ledger)
- **Agent role:** agent-2
- **Report file:** `F02_BAR_DISCLOSURES.md` (workspace root)
- **Workspace:** full Windows source copy `C:\agent-kit`; no Xcode (mark Mac items PENDING MAC).

## Context
Known project disclosures mention missing/ambiguous bar resources: `M_UI_BurnFireField`, `MI_Boot_Fam_ChromaKey`, `Bar_Souls` data conflict, and `T_Num_10`. Phone resources contain `img/t_num_10.png`, soul widgets (`WB_GameMenu_SoulButton.json`, `WB_SoulResult*`), and bar/scene assets. U14/U16/U17 Mac verification is owned elsewhere; do **not** touch U14 `MatchUI.swift` game-menu/VFX code unless a Bar-only file absolutely requires it (if so keep to a single minimal documented line).

## Goal
Audit and, where real evidence exists, fix the bar/souls disclosure items in bar-focused source files (`Sources/BarView.swift`, `Sources/BarRenderer.swift`, `Sources/BarData.swift`, `Sources/BarShaders.swift`, and only minimal related files if justified):
- Confirm whether `T_Num_10`/glass marker uses the real `img/t_num_10.png` correctly and whether any fallback path can render nil.
- Check `Bar_Souls` / soul HUD assets for truncation/conflict; verify phone/workspace rows or source usage and fix if a concrete mapping bug exists.
- Search source/resources for `M_UI_BurnFireField`, `MI_Boot_Fam_ChromaKey`, `ChromaKey`, bottle glow/burn effects; map to real available assets where possible or document precisely that they are absent/out-of-scope and any safe fallback.
- Avoid changing accepted U11/U13 rule math or U14 menu/U17 match behavior. Do not edit task progress files or assign units.

## Verification / Deliverable
- Static checks only on Windows: WB/resource name validation, diff, Swift syntax delimiter scan; mark Mac build/simulator/device checks **PENDING MAC**. Never fabricate Mac output.
- Write `F02_BAR_DISCLOSURES.md`: exact file:line changes, asset evidence (hashes/paths/sizes), verification results, remaining gaps/disclosures, final summary. Save early and update as you go.
