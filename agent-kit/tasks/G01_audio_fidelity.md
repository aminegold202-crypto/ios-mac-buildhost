# Task G01 — Audio fidelity: original BGM / SE / voice + settings volumes (overall-faithful package)

- **Unit:** G01 (overall-fidelity package; NOT part of the v1.2 20-unit / F-series ledger; never count in task4 X/20)
- **Agent role:** coding agent on Windows RDP (`C:\agent-kit`, no Xcode/simulator/device)
- **Report file:** `G01_AUDIO_FIDELITY.md` (workspace root)
- **Ownership:** You own G01 only. Do NOT touch task*.txt, fuction.txt, overall.txt, set-progress.sh, queue/current-task files; do not assign/queue units. Keep edits scoped to audio integration; do not alter U14 game-menu functions or accepted rule math.

## Goal
Replace the current log-only sound cues with a real, evidence-backed audio engine that plays the original game's BGM, SE and voice lines, honoring the Settings volume categories. No fake beeps/tones and no simplified placeholder audio.

## Reference material (workspace)
- Recovered UE C++ reference: `reference/reflux-player/Player/Source/DrunkenGoddess/` — read `DGAssets.cpp/.h` (Bink Audio decode/playback, `Sound`/`PlayBGM`/loop/volume), `DGScript.cpp`, `DGLua.cpp`, `DGMatch.cpp`, `DGMatchUI.cpp`, `DGMenus.cpp`, `DGSearch.cpp`, `DGScreen.cpp`, `DGPublic.cpp`, `DGRules.cpp`.
- Data: `Resources/data/Scripts.json` (search for `PlayBGM`, `SetBGMVolume`, `StopBGM`, `BGMVolume`, `SE`, `Voice`, `Sound`, `PlayFamAnimNoVoice`, `CS_Search_BarDrink_*Voice`), `Seq.json`, `pack_data` JSON, `Sources/GameData.swift` (`BGMBand`, `BattleBGMByAlcohol`, `SearchBGM`), `Sources/Settings.swift`/`SettingsUI.swift` (volume slots), `Sources/Flow.swift`, `MatchUI.swift`, `BarView.swift`, `WBView.swift`.
- Resource inventory: `reference/resources-manifest.txt` (full list of current phone/native Resources; note Windows workspace only carries `Resources/wb`, `text`, `data`; original binary audio is NOT in the workspace).
- Disclosures/status: `context/status.md`, `context/evidence-ledger.md`, F-series reports present in workspace.

## Method
1. Inventory every sound trigger/cue in current `Sources/` (grep `SE `, `BGM`, `Sound`, `Voice`, `Audio`) with `file:line`, and map each to its original name in `Scripts.json`/`GameData`/C++ reference. Produce a table: cue id → trigger site → original script/data source → expected loop/one-shot/volume group.
2. Determine original asset names/paths from `DGAssets.cpp`, `Scripts.json`, `Seq.json`, `GameData.swift`, `Resources/data/...` (`Sound`/`BGM` references) and write `docs/AUDIO_ASSET_MANIFEST.md` (cue → original game asset path/format, e.g. `.binka`/`.wav`/`.ogg`).
3. Implement `Sources/AudioEngine.swift` (AVFoundation `AVAudioEngine`/`AVAudioPlayer`, iOS 16 target, no third-party deps):
   - BGM: title/menu/bar/search/match bands from original data, loop/crossfade/stop, `BattleBGMByAlcohol` minAlcohol thresholds, `SearchBGM`, ChallengeBGMLevel if evidenced; pause/resume with U14 game-menu pause and app background/interruption handling; audio session category/mix options appropriate for game.
   - SE: one-shot pool honoring triggers currently log-only in match (card select/draw/discard/error, bottle/glass, coin flip, round/result, UI click) and bar/search/event.
   - Voice: dialogue/Fam/event voice lines keyed by original data (`DA_LocalizeTextData_*`/voice fields evidenced in Scripts.json), with `NoVoice` variants respected.
   - Volume: honor Settings' BGM/SE/Voice volume fields live when sliders change; zero volume must silence that category.
   - Missing-asset behavior: if a cue's source audio file is absent from the bundle, log once per cue (`Audio: missing asset <cue>`) and remain silent — never synthesize a tone or substitute another cue.
4. Asset pipeline: add `scripts/extract_audio.py` (or documented Windows/Linux script) that extracts/decodes the original game's BGM/SE/voice from the original game files into `Resources/audio/<cue>.<ext>` per the manifest. If original binaries are unavailable in your workspace, state that clearly as **PENDING ASSET (main must supply/extract)** and include the exact input files (original UE pak/ucas/utoc or `.binka`/`.wav` sources) and expected outputs; do not fake binary files.
5. Wire cue triggers to `AudioEngine` at existing logical sites in `Flow.swift`, `MatchUI.swift`, `MatchCards.swift`, `MatchFlowUI.swift`, `BarView.swift`, `WBView.swift`, `SettingsUI.swift`, etc. Keep changes minimal and avoid breaking existing debug hooks (`DG_*` env) and accepted v1.2 flow.
6. Static checks on Windows only: delimiter/syntax scan, symbol grep, JSON validation. Mark `xcrun swiftc -parse Sources/*.swift`, simulator build/run, and device build as **PENDING MAC** (never fabricate Mac output).

## Deliverables
- Source changes in `Sources/` + `scripts/extract_audio.py` (+ manifest docs).
- `G01_AUDIO_FIDELITY.md` updated early/often with: cue inventory table, files changed (`file:line`), evidence references, static checks, PENDING MAC checklist, PENDING ASSET list with exact original inputs/outputs, disclosures/approximations.
- Finish with a concise summary of what is implemented vs pending asset extraction/Mac verification.
