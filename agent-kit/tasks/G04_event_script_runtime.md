# Task G04 — Event-script runtime: port DGScript/DGLua interpreter + data-driven events (overall-faithful package)

- **Unit:** G04 (overall-fidelity package; NOT part of the v1.2 20-unit / F-series ledger; never count in task4 X/20)
- **Agent role:** coding agent on Windows RDP (`C:\agent-kit`, no Xcode/simulator/device)
- **Report file:** `G04_EVENT_SCRIPT_RUNTIME.md` (workspace root)
- **Ownership:** You own G04 only. Do NOT touch task*.txt, fuction.txt, overall.txt, set-progress.sh, queue/current-task files; do not assign/queue units. Do not alter U14 menu functions; coordinate with G05 (endings/credits) by exposing clean event-end hooks.

## Goal
Replace the hardcoded opening-only event handling in `Flow.swift` with a real data-driven event script runtime equivalent to the original game's `DGScript`/`DGLua` system, capable of executing the event/challenge/ending scripts in `Scripts.json` and `Resources/data/Game/EventScript/**`.

## Reference material (workspace)
- C++ reference: `reference/reflux-player/Player/Source/DrunkenGoddess/DGScript.cpp/.h`, `DGLua.cpp/.h` (and `Lua/`), `DGData.cpp/.h`, `DGScreen.cpp/.h`, `DGMenus.cpp/.h`, `DGUI.cpp/.h`, `DGPublic.cpp/.h`, `DGMatch.cpp`, `DGSearch.cpp`, `DGShot.cpp/.h`, `DGStage.cpp`.
- Data: `Resources/data/Scripts.json` (127 `CS_*` scripts incl. `CS_EVENT_000..`, `CS_EVENT_010..`, `CS_EVENT_CHALLENGE_*`, `CS_EVENT_END*`, `CS_Comic_*`, `CS_Search_*`), `Seq.json`, `AuraPoints.json`, `Resources/data/Game/EventScript/Event/**`, `StaffRoll/**`, `Resources/data/Game/Gameplay/MainGame/**`, WB JSON for event screens/dialogues/choices (`WB_ComicEvent`, `WB_Choise*`, `WB_CommonDialogue*`, `WB_PaperFlipbook`, `WB_Event*`, `WB_PlayerAnimation`, etc.).
- Current port: `Sources/Flow.swift` (`CS_EVENT_*` flow, hardcoded `showComicOpen`…`showFullCG` then `startMatch`), `MatchUI.swift`, `WBView.swift`, `Widgets.swift`, `GameData.swift`, `Rules.swift`.

## Method
1. Reverse-engineer the script command set from `DGScript.cpp`/`DGLua.cpp`/`Scripts.json`: list every command/opcode and data structure used by scripts (e.g. `unless`, `if`, `goto`, `do`, `pick`, `set`, `jump`, `call`, `dialogue`, `comic`, `movie`, `SE`, `BGM`, `set`, `flag`, `event`, `famrule`, etc.), with `file:line` evidence and semantics. Note which opcodes occur in which scripts and any Lua VM subset (`DGLua.cpp`).
2. Implement Swift runtime (new files e.g. `Sources/ScriptRuntime.swift`, `ScriptParser.swift`, `EventScene.swift`):
   - Parse `Scripts.json` (and referenced data tables) without lossy approximations; execute opcodes/conditions/expressions against game state (flags, souls, items, wins/levels, settings).
   - Scene host that renders real event UI using WB assets (`WB_ComicEvent`, `WB_Choise*`, `WB_CommonDialogue*`, `WB_PaperFlipbook`, etc.) and plays event media/lines via existing view/audio hooks; support save of event position/flags where original does.
   - Handle event selection/lookup from current game state (post-game-over, challenge, endings, opening) and completion callbacks (e.g. `onEventFinished(eventId)`), exposing hooks G05/G06 can call.
3. Update `Flow.swift` to run events via the runtime instead of hardcoding only the opening scenes: opening must still reproduce the verified sequence (or use equivalent scripts where data exists — if opening is hand-built due missing script pieces, state why with evidence); after match/game-over, route to the appropriate event/challenge/ending script. Preserve existing debug hooks (`DG_*`) used by Mac tests; label any behavior that intentionally differs from legacy opening stand-in.
4. Enumerate remaining unsupported opcodes/external calls explicitly in the report; never silently skip an opcode (log/error with script id + pc). Static checks on Windows only; mark `xcrun swiftc -parse`, simulator build/run/screenshots as **PENDING MAC**.

## Deliverables
- New runtime source files + Flow integration + `G04_EVENT_SCRIPT_RUNTIME.md` updated early/often: opcode coverage table, scripts covered/runnable, files changed (`file:line`), static checks, PENDING MAC test plan (opening flow, post-match event, challenge event, ending event, dialogue/choice inputs), disclosures.
- Finish with concise summary.
