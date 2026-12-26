# Task G08 — 3D intro/bar visual fidelity residue (overall-faithful package)

- **Unit:** G08 (overall-fidelity package; NOT part of the v1.2 20-unit / F-series ledger; never count in task4 X/20)
- **Agent role:** coding agent on Windows RDP (`C:\agent-kit`, no Xcode/simulator/device)
- **Report file:** `G08_INTRO_3D_FIDELITY.md` (workspace root)
- **Ownership:** You own G08 only. Do NOT touch task*.txt, fuction.txt, overall.txt, set-progress.sh, queue/current-task files; do not assign/queue units. Keep changes in renderer/shader/intro-bar files; do not alter match rules or U14 menu functions.

## Goal
Improve the custom Metal 3D intro walk + bar scene to remove disclosed visual deviations from the original UE scene: EV walk lighting (right pillar dark, floor tiles bright), MG backlight panels uniform, guide/subtitle layout approximations, dynamic bottle lighting, and missing post-processing (exposure/tone mapping/DOF/bloom approximations).

## Reference material (workspace)
- Disclosures: `context/evidence-ledger.md`, `context/status.md`, `context/v12-inventory.md`, `reference/bar-json/*` (`bar_orig_mats.json`, `bar_layout.json`, `bar_assets.json`, `bar_walk.json`, `bar_meta.json`), `reference/resources-manifest.txt`.
- C++ reference: `reference/reflux-player/Player/Source/DrunkenGoddess/DGStage.cpp/.h`, `DGShot.cpp/.h`, `DGFemme.cpp/.h`, `DGAura.cpp/.h`, `DGFirefly.cpp/.h`, `DGSearch.cpp`, `DGAssets.cpp/.h`, `DGPublic.cpp`, `DGScreen.cpp`.
- Current port: `Sources/BarRenderer.swift`, `Sources/BarShaders.swift`, `Sources/BarView.swift`, `Sources/Flow.swift` (walk/intro/bar), `Sources/WBView.swift` (guide/subtitle UI), `Sources/Settings.swift` (`specialEffect`, FOV/speed apply), `Sources/MatchUI.swift` (only if shared post/VFX helper needed; minimal).

## Method
1. Compare current renderer/shader constants with `bar_orig_mats.json`, `bar_layout.json`, and C++ stage/lighting code: list each known deviation with exact current parameter/line and original evidence (light entity color/intensity/falloff/position, emissive panels, floor tile materials, exposure/tonemap, bloom, bottle light response, fog/depth-of-field if present).
2. Implement concrete renderer/shader changes (`BarRenderer.swift`, `BarShaders.swift`, `BarView.swift`, new helper files as needed):
   - Per-light/per-material values from `bar_orig_mats.json`/layout; fix EV walk right pillar darkness and floor tile over-brightness; vary MG backlight panels per original; add dynamic bottle lighting/emissive response; improve tone mapping/exposure/bloom/DOF approximations toward original UE look.
   - Guide/subtitle layout: align UI overlays with original WB layout/data (`WB_Guide_Button`, subtitle/guide configs in `Resources/wb`/`Resources/data`) using existing WBView primitives; respect safe area/device scaling.
   - Respect `Settings.specialEffect` toggle and existing debug/env hooks (`DG_*` walk/scene switches used by Mac screenshots). Performance-conscious Metal; no placeholder textures.
3. If some visual elements depend on missing textures/materials not in `Resources`, list exact expected assets and sources as **PENDING ASSET**; do not invent art.
4. Static checks on Windows only (delimiter/syntax scan, shader syntax review). Mark `xcrun swiftc -parse`, simulator build + before/after screenshots as **PENDING MAC**; give exact env commands/shot list for Mac verification.

## Deliverables
- Renderer/shader/UI edits + `G08_INTRO_3D_FIDELITY.md` updated early/often: deviation table (current vs original evidence), files changed (`file:line`), static checks, PENDING MAC before/after screenshot plan, PENDING ASSET/disclosures.
- Finish with concise summary.
