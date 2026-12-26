# Task G11 — Title / menu / comics-CG gallery + transition fidelity (overall-faithful package)

- **Unit:** G11 (overall-fidelity package; NOT part of the v1.2 20-unit / F-series ledger; never count in task4 X/20)
- **Agent role:** coding agent on Windows RDP (`C:\agent-kit`, no Xcode/simulator/device)
- **Report file:** `G11_MENU_COMICS_GALLERY.md` (workspace root)
- **Ownership:** You own G11 only. Do NOT touch task*.txt, fuction.txt, overall.txt, set-progress.sh, queue/current-task files; do not assign/queue units. Stay out of G01–G08 scopes: event-script runtime/opening events (G04), endings/credits/staff roll (G05), meta screens TrickList/TipsList/SoulResult/ItemGet/reward dialogues/save-continue (G06), 3D intro/bar renderer (G08), text table system (G10).

## Goal
Close title/front-end/menu/comic-CG presentation gaps: real Title screen behavior and menu routing, difficulty flow, comic/door/event comic viewer and CG viewing/gallery where originally available, menu transitions/animations, and any title/top-menu WB widgets not yet faithfully wired.

## Reference material (workspace)
- Reference: `reference/reflux-player/Player/Source/DrunkenGoddess/DGMenus.cpp/.h`, `DGStage.cpp/.h`, `DGShot.cpp/.h`, `DGUI.cpp/.h`, `DGScript.cpp/.h`, `DGScreen.cpp/.h`, `DGMatch.cpp`, `DGPublic.cpp`.
- Data/resources: `Resources/wb/WB_Title*.json`, `WB_Comic*.json`, `WB_GameMenu*.json` (entries only), `WB_Top*` / `WB_Menu*` (discover via `ls Resources/wb`), WB layout trees referenced by those screens; `Resources/data/Scripts.json` (`CS_Comic_*`, `CS_EVENT_000*` scene selectors only as evidence), `Resources/data/Game/EventScript/**`, `Resources/data/Game/Gameplay/MainGame/**`, `Resources/text/*.json`, `reference/resources-manifest.txt`.
- Current port: `Sources/Flow.swift` (Title / New Game / Continue / Settings / Credits / Quit / Difficulty / `showComic*` / `showFullCG` / `presentComic` / `StageVC`), `WBView.swift`, `Widgets.swift`, `Anim.swift`, `WB.swift`, `GameData.swift`, `SettingsUI.swift`.
- Disclosures: `context/evidence-ledger.md`, `context/status.md`, F-series reports present in workspace.

## Method
1. Evidence matrix of every title/front-end/comic-CG screen and transition: original trigger, WB widget/tree, animation/timing/input, state changes, and current-port implementation (`file:line`), listing concrete deviations/gaps.
2. Implement evidenced gaps with minimal scope (new `Sources/FrontEnd*.swift` or carefully scoped edits): Title layout/animations/hover/focus, button routing to real settings/credits/continue/new-game flows (G05 supplies credits scene when present; otherwise keep existing hook and document integration), difficulty screen, comic/door/presentation transitions, comic viewer paging/skip/replay behavior, CG/full-scene display, any original menu/gallery entries that can be reached (e.g. comic/CG gallery if evidenced in C++/WB; do not invent entries).
3. Replace any placeholder/stand-in presentation disclosed for these screens with real WB/data-driven rendering. Missing binary media must be listed as **PENDING ASSET (main must supply)** with exact original name/path; never fake art or text.
4. Preserve verified opening flow and U14 game-menu behavior; do not modify `Sources/BarRenderer.swift`/`BarShaders.swift` (G08) or `Sources/Search*` (G02/G03). Static checks on Windows only; mark `xcrun swiftc -parse`, simulator build/screenshots as **PENDING MAC**.

## Deliverables
- Source files/edits + `G11_MENU_COMICS_GALLERY.md` updated early/often: screen matrix with evidence, files changed (`file:line`), static checks, PENDING MAC checklist/screenshot list, PENDING ASSET list, disclosures.
- Finish with a concise summary.
