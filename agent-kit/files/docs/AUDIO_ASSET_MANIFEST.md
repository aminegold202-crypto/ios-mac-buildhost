# Audio asset manifest (G01)

Map of every cue the iOS port audio engine can ask for to the original Drunken Goddess soundtrack/SE/voice asset. Generated from the shipped data (`Resources/data/Scripts.json`, `Resources/data/Game/Gameplay/MainGame/Level/DA_GameLevel_*.json`, the other `Resources/data` JSON tables, `Resources/wb/*.json`) and the recovered UE C++ reference (`reference/reflux-player/Player/Source/DrunkenGoddess/`).

**Current status: PENDING ASSET (main must supply/extract).** The original game audio binaries are not present in this workspace (`Resources/` carries only `data`, `text`, `wb`), so no files under `Resources/audio/` exist yet. `scripts/extract_audio.py` never synthesizes audio or writes placeholder files; until the original assets are extracted every cue stays silent and the engine logs `Audio: missing asset <cue id>` once per cue.

## Original asset locations and format

- Original UE object paths: `/Game/Bacchus/Audio/BGM/<name>`, `/Game/Bacchus/Audio/SE/<name>` (some cues live in `SE/Footstep/`), `/Game/Bacchus/Audio/ME/<name>` (`me001/me002/me004/me006/me007/me008`), `/Game/Bacchus/Audio/Voice/<key>` (`DGUI.cpp:337,346`; `DGScript.cpp:279,284-288,318`; `DGAssets.cpp:116-124`).
- Cooked format: Unreal Bink Audio (`.binka`, decoded with `vgmstream-cli` or RAD `bink2wav`/`bink2wav64`) or 16-bit PCM `.wav`; UE package containers are `.pak` (unpacked with `repak`) or IoStore `.utoc` + `.ucas` (exported with `retoc`).
- Port output: flat bundle files `Resources/audio/<Category>_<cue>.wav` (16-bit PCM WAV preferred). `AudioEngine.swift` also accepts `.m4a`, `.caf`, `.aiff`, `.aif`, `.mp3` in that order after `.wav`, and honours the `DG_AUDIO_DIR` environment override for simulator/runtime tests.
- Naming rules (`DGScript.cpp:277-278`): `-` becomes `_`, a leading `SC_` is stripped, `MainGame_Board_Count_Up` aliases `RoundCountUp`; footsteps keep the last component (`SE_Footstep_Bar_L.wav`, etc.).

## Cue counts

| Category | Bundle prefix | Volume group | Cues |
|---|---|---|---:|
| BGM | `BGM_` | Master x BGM | 31 |
| ME (music stingers / jingles played through `PlaySE`) | `ME_` | Master x SE | 6 |
| SE | `SE_` | Master x SE | 149 |
| Voice | `Voice_` | Master x Voice | 653 |
| **Total** | | | **839** |

Lookup order for generic `PlaySE`/`Sound()` names: `SE_` -> `Voice_` -> `ME_` -> `BGM_` (`DGScript.cpp:279-288`); a cue resolved under `Voice_` uses the Voice volume category, every other SE/ME/BGM-sourced SE uses the SE category. Engine BGM calls require `BGM_<name>`.

## How to extract

```sh
# list every expected cue (human readable / JSON)
python3 scripts/extract_audio.py --list
python3 scripts/extract_audio.py --list --json

# from exported legacy files (.binka/.wav/...) preserving Audio/<Category>/<name>
python3 scripts/extract_audio.py --source /path/to/exported/Bacchus/Audio --out Resources/audio

# from a UE .pak (needs repak on PATH or --repak)
python3 scripts/extract_audio.py --pak /path/to/DrunkenGoddess.pak --out Resources/audio

# from IoStore .utoc/.ucas (needs retoc on PATH or --retoc)
python3 scripts/extract_audio.py --utoc pakchunk0-Windows.utoc --ucas pakchunk0-Windows.ucas --ue-version UE5_3 --out Resources/audio
```

External tools (not bundled): `repak` (unpack .pak), `retoc` (IoStore -> legacy), `vgmstream-cli` or `bink2wav`/`bink2wav64` (.binka decode), `ffmpeg` (transcode to 16-bit PCM WAV). Without a source argument the script prints **PENDING ASSET** and exits with code 2.

## Complete cue table

### BGM (31 cues)

| Output file (`Resources/audio/`) | Original asset path | Kind | Evidence |
|---|---|---|---|
| `BGM_bgm010.wav` | `/Game/Bacchus/Audio/BGM/bgm010` | loop (event) | C++: DGMenus.cpp:155 title BGM / CS_EVENT_000_00, Scripts.json:CS_EVENT_000_00:PlayBGM, Scripts.json:CS_EVENT_END02_00:PlayBGM |
| `BGM_bgm020_1.wav` | `/Game/Bacchus/Audio/BGM/bgm020_1` | loop (base, battle) | DA_GameLevel_01.json:BattleBGMByAlcohol(minAlcohol=0) |
| `BGM_bgm020_2.wav` | `/Game/Bacchus/Audio/BGM/bgm020_2` | loop (base, battle) | DA_GameLevel_01.json:BattleBGMByAlcohol(minAlcohol=7) |
| `BGM_bgm020_4.wav` | `/Game/Bacchus/Audio/BGM/bgm020_4` | loop (base, battle) | DA_GameLevel_01.json:BattleBGMByAlcohol(minAlcohol=14) |
| `BGM_bgm030_1.wav` | `/Game/Bacchus/Audio/BGM/bgm030_1` | loop (base, battle) | DA_GameLevel_02.json:BattleBGMByAlcohol(minAlcohol=0) |
| `BGM_bgm030_2.wav` | `/Game/Bacchus/Audio/BGM/bgm030_2` | loop (base, battle) | DA_GameLevel_02.json:BattleBGMByAlcohol(minAlcohol=14) |
| `BGM_bgm030_4.wav` | `/Game/Bacchus/Audio/BGM/bgm030_4` | loop (base, battle) | DA_GameLevel_02.json:BattleBGMByAlcohol(minAlcohol=27) |
| `BGM_bgm040_1.wav` | `/Game/Bacchus/Audio/BGM/bgm040_1` | loop (base, battle) | DA_GameLevel_03.json:BattleBGMByAlcohol(minAlcohol=0) |
| `BGM_bgm040_2.wav` | `/Game/Bacchus/Audio/BGM/bgm040_2` | loop (base, battle) | DA_GameLevel_03.json:BattleBGMByAlcohol(minAlcohol=21) |
| `BGM_bgm040_4.wav` | `/Game/Bacchus/Audio/BGM/bgm040_4` | loop (base, battle) | DA_GameLevel_03.json:BattleBGMByAlcohol(minAlcohol=41) |
| `BGM_bgm050_1.wav` | `/Game/Bacchus/Audio/BGM/bgm050_1` | loop (base, battle) | DA_GameLevel_04.json:BattleBGMByAlcohol(minAlcohol=0) |
| `BGM_bgm050_2.wav` | `/Game/Bacchus/Audio/BGM/bgm050_2` | loop (base, battle) | DA_GameLevel_04.json:BattleBGMByAlcohol(minAlcohol=27) |
| `BGM_bgm050_4.wav` | `/Game/Bacchus/Audio/BGM/bgm050_4` | loop (base, battle) | DA_GameLevel_04.json:BattleBGMByAlcohol(minAlcohol=54) |
| `BGM_bgm060_1.wav` | `/Game/Bacchus/Audio/BGM/bgm060_1` | loop (base, battle) | DA_GameLevel_05.json:BattleBGMByAlcohol(minAlcohol=0) |
| `BGM_bgm060_2.wav` | `/Game/Bacchus/Audio/BGM/bgm060_2` | loop (base, battle) | DA_GameLevel_05.json:BattleBGMByAlcohol(minAlcohol=28) |
| `BGM_bgm060_4.wav` | `/Game/Bacchus/Audio/BGM/bgm060_4` | loop (base, battle) | DA_GameLevel_05.json:BattleBGMByAlcohol(minAlcohol=55) |
| `BGM_bgm070.wav` | `/Game/Bacchus/Audio/BGM/bgm070` | loop (event) | C++: DGMatch.cpp:69/124 SearchMusic fallback / L1 SearchBGM / CS_EVENT_000_00, DA_GameLevel_01.json:SearchBGM, Scripts.json:CS_EVENT_000_00:PlayBGM (+1 more) |
| `BGM_bgm080.wav` | `/Game/Bacchus/Audio/BGM/bgm080` | loop (base, search) | DA_GameLevel_02.json:SearchBGM |
| `BGM_bgm090.wav` | `/Game/Bacchus/Audio/BGM/bgm090` | loop (base, search) | DA_GameLevel_03.json:SearchBGM |
| `BGM_bgm100.wav` | `/Game/Bacchus/Audio/BGM/bgm100` | loop (base, search) | DA_GameLevel_04.json:SearchBGM |
| `BGM_bgm110.wav` | `/Game/Bacchus/Audio/BGM/bgm110` | loop (event) | Scripts.json:CS_EVENT_090_00:PlayBGM, Scripts.json:CS_Search_Painting_FamRoom:PlayBGM |
| `BGM_bgm120.wav` | `/Game/Bacchus/Audio/BGM/bgm120` | loop (event) | Scripts.json:CS_Search_FamTalk_Normal:PlayBGM |
| `BGM_bgm130.wav` | `/Game/Bacchus/Audio/BGM/bgm130` | loop (event) | Scripts.json:CS_Battle_Win:PlayBGM, Scripts.json:CS_EVENT_010_00:PlayBGM |
| `BGM_bgm140.wav` | `/Game/Bacchus/Audio/BGM/bgm140` | loop (base, search) | DA_GameLevel_05.json:SearchBGM |
| `BGM_bgm150_2.wav` | `/Game/Bacchus/Audio/BGM/bgm150_2` | loop (event) | C++: CS_EVENT_000_01 bar scene event tune, Scripts.json:CS_Battle_Lose:PlayBGM, Scripts.json:CS_EVENT_000_01:PlayBGM (+1 more) |
| `BGM_bgm160.wav` | `/Game/Bacchus/Audio/BGM/bgm160` | loop (event) | C++: DGMatch.cpp:69 SearchMusic loss (LoseSearchBGM), Scripts.json:CS_EVENT_230_00:PlayBGM, Scripts.json:CS_EVENT_END02_00:PlayBGM (+4 more) |
| `BGM_bgm170.wav` | `/Game/Bacchus/Audio/BGM/bgm170` | loop (event) | Scripts.json:CS_EVENT_CHALLENGE_100_00:PlayBGM, Scripts.json:CS_EVENT_END10_00:PlayBGM |
| `BGM_bgm180.wav` | `/Game/Bacchus/Audio/BGM/bgm180` | loop (event) | Scripts.json:CS_EVENT_120_00:PlayBGM, Scripts.json:CS_Search_FamTalk_Normal:PlayBGM |
| `BGM_bgm190.wav` | `/Game/Bacchus/Audio/BGM/bgm190` | loop (event) | Scripts.json:CS_EVENT_220_00:PlayBGM, Scripts.json:CS_EVENT_230_00:PlayBGM |
| `BGM_bgm200.wav` | `/Game/Bacchus/Audio/BGM/bgm200` | loop (event) | Scripts.json:CS_EVENT_020_00:PlayBGM, Scripts.json:CS_EVENT_100_00:PlayBGM, Scripts.json:CS_EVENT_120_00:PlayBGM (+5 more) |
| `BGM_bgm210.wav` | `/Game/Bacchus/Audio/BGM/bgm210` | one-shot (event) | Scripts.json:CS_EVENT_END10_00:PlayBGM |

### ME (6 cues)

| Output file (`Resources/audio/`) | Original asset path | Kind | Evidence |
|---|---|---|---|
| `ME_me001.wav` | `/Game/Bacchus/Audio/ME/me001` | one-shot/loop | C++: DGMenus.cpp / CS_Title_Continue script asset (SE or ME folder), Scripts.json:CS_Title_Continue:PlaySE |
| `ME_me002.wav` | `/Game/Bacchus/Audio/ME/me002` | one-shot/loop | C++: Scripts.json PlaySE (SE or ME folder), Scripts.json:CS_Battle_Win:PlaySE, Scripts.json:CS_EVENT_010_00:PlaySE (+4 more) |
| `ME_me004.wav` | `/Game/Bacchus/Audio/ME/me004` | one-shot/loop | C++: Scripts.json PlaySE (SE or ME folder), Scripts.json:CS_Battle_Draw:PlaySE, Scripts.json:CS_Battle_Lose:PlaySE (+2 more) |
| `ME_me006.wav` | `/Game/Bacchus/Audio/ME/me006` | one-shot/loop | C++: DGScript.cpp:938 / Scripts.json PlaySE (SE or ME folder), Scripts.json:CS_Search_GetKey_Gold:PlaySE, Scripts.json:CS_Search_GetKey_Silver:PlaySE |
| `ME_me007.wav` | `/Game/Bacchus/Audio/ME/me007` | one-shot/loop | C++: CS_Title_Exit script asset (SE or ME folder), Scripts.json:CS_Menu_Exit:PlaySE, Scripts.json:CS_Title_Exit:PlaySE |
| `ME_me008.wav` | `/Game/Bacchus/Audio/ME/me008` | one-shot/loop | C++: Scripts.json PlaySE (SE or ME folder), Scripts.json:CS_Battle_Start:PlaySE |

### SE (149 cues)

| Output file (`Resources/audio/`) | Original asset path | Kind | Evidence |
|---|---|---|---|
| `SE_ArtNext.wav` | `/Game/Bacchus/Audio/SE/ArtNext` | one-shot/loop | Scripts.json:CS_EVENT_000_00:PlaySE, Scripts.json:CS_EVENT_000_01:PlaySE |
| `SE_BATTLE_TRICK_PUKEYKISS_000.wav` | `/Game/Bacchus/Audio/SE/BATTLE_TRICK_PUKEYKISS_000` | one-shot/loop | Scripts.json:CS_Trick_PukeyKiss:PlaySE |
| `SE_BATTLE_TRICK_PUKEYKISS_010.wav` | `/Game/Bacchus/Audio/SE/BATTLE_TRICK_PUKEYKISS_010` | one-shot/loop | Scripts.json:CS_Trick_PukeyKiss:PlaySE |
| `SE_BATTLE_TRICK_PUKEYKISS_020.wav` | `/Game/Bacchus/Audio/SE/BATTLE_TRICK_PUKEYKISS_020` | one-shot/loop | Scripts.json:CS_Trick_PukeyKiss:PlaySE |
| `SE_BATTLE_TRICK_PUKEYKISS_030.wav` | `/Game/Bacchus/Audio/SE/BATTLE_TRICK_PUKEYKISS_030` | one-shot/loop | Scripts.json:CS_Trick_PukeyKiss:PlaySE |
| `SE_BATTLE_WIN_PHASE010_010.wav` | `/Game/Bacchus/Audio/SE/BATTLE_WIN_PHASE010_010` | one-shot/loop | Scripts.json:CS_Battle_Win:PlaySE, Scripts.json:CS_EVENT_110_00:PlaySE |
| `SE_BATTLE_WIN_PHASE010_030.wav` | `/Game/Bacchus/Audio/SE/BATTLE_WIN_PHASE010_030` | one-shot/loop | Scripts.json:CS_Battle_Win:PlaySE, Scripts.json:CS_EVENT_110_00:PlaySE |
| `SE_Blackout.wav` | `/Game/Bacchus/Audio/SE/Blackout` | one-shot/loop | Scripts.json:CS_Battle_Lose:PlaySE |
| `SE_Bodyfall.wav` | `/Game/Bacchus/Audio/SE/Bodyfall` | unknown | C++: DGMatchUI.cpp:498 board tilt |
| `SE_Book_Open.wav` | `/Game/Bacchus/Audio/SE/Book_Open` | one-shot/loop | Scripts.json:CS_Search_Tips:PlaySE |
| `SE_BottleChange.wav` | `/Game/Bacchus/Audio/SE/BottleChange` | unknown | C++: DGMatch.cpp:206 bottles |
| `SE_CRIME.wav` | `/Game/Bacchus/Audio/SE/CRIME` | one-shot/loop | Scripts.json:CS_Search_GetKey_Gold:PlaySE, Scripts.json:CS_Search_GetKey_Silver:PlaySE |
| `SE_CancelSelected.wav` | `/Game/Bacchus/Audio/SE/CancelSelected` | unknown | C++: DGMatch.cpp:286 / DGMenus.cpp / DGSearch.cpp, wb/WB_Setting.json:ClickedSlateSound, wb/WB_SoulTrickResult.json:ReturnSound (+2 more) |
| `SE_ChallengeBonus.wav` | `/Game/Bacchus/Audio/SE/ChallengeBonus` | unknown | C++: DGMatchUI.cpp |
| `SE_CheckButton.wav` | `/Game/Bacchus/Audio/SE/CheckButton` | unknown | C++: DGSearch.cpp |
| `SE_CheersReaction.wav` | `/Game/Bacchus/Audio/SE/CheersReaction` | unknown | C++: DGMatch.cpp:438 |
| `SE_ClickButton.wav` | `/Game/Bacchus/Audio/SE/ClickButton` | unknown | C++: DGScreen.cpp:62 default UDGButton::Press, wb/WB_ChoiseSimpleButton.json:ClickedSlateSound, wb/WB_Common_SkipButton.json:ClickedSlateSound (+19 more) |
| `SE_ClickButton_Important.wav` | `/Game/Bacchus/Audio/SE/ClickButton_Important` | unknown | C++: DGMenus.cpp:170 challenge choice button |
| `SE_ClickHand.wav` | `/Game/Bacchus/Audio/SE/ClickHand` | unknown | C++: DGMatchUI.cpp:206,265 hand buttons SoundClick |
| `SE_ClickLeftHand2.wav` | `/Game/Bacchus/Audio/SE/ClickLeftHand2` | unknown | C++: DGMatchUI.cpp (hand) / MatchFlowUI port cue sites |
| `SE_ClickRightHand2.wav` | `/Game/Bacchus/Audio/SE/ClickRightHand2` | unknown | C++: DGMatchUI.cpp (hand) / MatchUI port cue sites |
| `SE_CloseBarDoor.wav` | `/Game/Bacchus/Audio/SE/CloseBarDoor` | one-shot/loop | Scripts.json:CS_EVENT_000_00:PlaySE, Scripts.json:CS_EVENT_END02_00:PlaySE |
| `SE_CloseFamDoor.wav` | `/Game/Bacchus/Audio/SE/CloseFamDoor` | one-shot/loop | Scripts.json:CS_EVENT_090_00:PlaySE, Scripts.json:CS_Search_FamRoomExit:PlaySE |
| `SE_Cointoss.wav` | `/Game/Bacchus/Audio/SE/Cointoss` | one-shot/loop | Scripts.json:CS_Trick_HeavenHell:PlaySE |
| `SE_Cointoss_Decided.wav` | `/Game/Bacchus/Audio/SE/Cointoss_Decided` | unknown | C++: DGMatch.cpp:307 |
| `SE_DoorBell.wav` | `/Game/Bacchus/Audio/SE/DoorBell` | unknown | C++: DGMenus.cpp:173,196 title new game, wb/WB_Title.json:PressedSlateSound |
| `SE_DoorIsLocked.wav` | `/Game/Bacchus/Audio/SE/DoorIsLocked` | one-shot/loop | Scripts.json:CS_Search_FamRoomDoor:PlaySE |
| `SE_Drinking.wav` | `/Game/Bacchus/Audio/SE/Drinking` | one-shot/loop | C++: DGMatch.cpp:428 / script PlaySE, Scripts.json:CS_EVENT_000_01:PlaySE, Scripts.json:CS_Search_AcquireSoul:PlaySE (+3 more) |
| `SE_DrinkingReaction.wav` | `/Game/Bacchus/Audio/SE/DrinkingReaction (lookup order SE/Voice/ME/BGM)` | unknown | C++: DGScript.cpp:641 / DA_NegaPulse.json BeatSound, Game/Gameplay/MainGame/Other/DA_NegaPulse.json:BeatSound |
| `SE_EVE_090_020_SE_1.wav` | `/Game/Bacchus/Audio/SE/EVE_090_020_SE_1` | one-shot/loop | Scripts.json:CS_EVENT_090_00:PlaySE |
| `SE_EVE_090_020_SE_2.wav` | `/Game/Bacchus/Audio/SE/EVE_090_020_SE_2` | one-shot/loop | Scripts.json:CS_EVENT_090_00:PlaySE |
| `SE_EVE_090_030_SE_BLACK.wav` | `/Game/Bacchus/Audio/SE/EVE_090_030_SE_BLACK` | one-shot/loop | Scripts.json:CS_EVENT_090_00:PlaySE |
| `SE_EVE_240_SE_KEYGLOW.wav` | `/Game/Bacchus/Audio/SE/EVE_240_SE_KEYGLOW` | one-shot/loop | Scripts.json:CS_EVENT_END09_00:PlaySE |
| `SE_EVE_END09_SE_KEY1.wav` | `/Game/Bacchus/Audio/SE/EVE_END09_SE_KEY1` | one-shot/loop | Scripts.json:CS_EVENT_END09_00:PlaySE |
| `SE_EVE_END09_SE_KEY2.wav` | `/Game/Bacchus/Audio/SE/EVE_END09_SE_KEY2` | one-shot/loop | Scripts.json:CS_EVENT_END09_00:PlaySE |
| `SE_EVE_END09_SE_KEY3.wav` | `/Game/Bacchus/Audio/SE/EVE_END09_SE_KEY3` | one-shot/loop | Scripts.json:CS_EVENT_END09_00:PlaySE |
| `SE_EVE_END09_SE_NOISE.wav` | `/Game/Bacchus/Audio/SE/EVE_END09_SE_NOISE` | one-shot/loop | Scripts.json:CS_EVENT_END09_00:PlaySE |
| `SE_Error.wav` | `/Game/Bacchus/Audio/SE/Error` | unknown | C++: DGMatch.cpp:216 / DGMenus.cpp / DGSearch.cpp, wb/WB_TipsList.json:LockedSound |
| `SE_ExpGauge_Loop.wav` | `/Game/Bacchus/Audio/SE/ExpGauge_Loop` | unknown | C++: DGMatch.cpp:519 growth gauge loop (named loop) |
| `SE_ExpGauge_Stop.wav` | `/Game/Bacchus/Audio/SE/ExpGauge_Stop` | unknown | C++: DGMatch.cpp growth gauge stop |
| `SE_ExtinguishLife.wav` | `/Game/Bacchus/Audio/SE/ExtinguishLife` | unknown | C++: DGSearch.cpp:498 |
| `SE_FamPunch.wav` | `/Game/Bacchus/Audio/SE/FamPunch` | one-shot/loop | Scripts.json:CS_FamAnim_Win_00:PlaySE |
| `SE_FemmeTrick_Bottle.wav` | `/Game/Bacchus/Audio/SE/FemmeTrick_Bottle` | one-shot/loop | Scripts.json:CS_Battle_FamRule_CutIn:PlaySE |
| `SE_FemmeTrick_Card.wav` | `/Game/Bacchus/Audio/SE/FemmeTrick_Card` | one-shot/loop | Scripts.json:CS_Battle_FamRule_CutIn:PlaySE |
| `SE_FemmeTrick_Combo1.wav` | `/Game/Bacchus/Audio/SE/FemmeTrick_Combo1` | one-shot/loop | Scripts.json:CS_Battle_FamRule_CutIn:PlaySE |
| `SE_FemmeTrick_Combo2.wav` | `/Game/Bacchus/Audio/SE/FemmeTrick_Combo2` | one-shot/loop | Scripts.json:CS_Battle_FamRule_CutIn:PlaySE |
| `SE_FemmeTrick_Rule.wav` | `/Game/Bacchus/Audio/SE/FemmeTrick_Rule` | one-shot/loop | Scripts.json:CS_Battle_FamRule_CutIn:PlaySE |
| `SE_FocusButton.wav` | `/Game/Bacchus/Audio/SE/FocusButton` | unknown | C++: DGScreen.cpp:225,324 default UDScreen::Focus, wb/WB_ChoiseSimpleButton.json:HoveredSlateSound, wb/WB_ChoiseSimpleButton.json:NavigatedSlateSound (+21 more) |
| `SE_FocusGlass.wav` | `/Game/Bacchus/Audio/SE/FocusGlass` | unknown | C++: DGStage.cpp:122 |
| `SE_FocusHand.wav` | `/Game/Bacchus/Audio/SE/FocusHand` | unknown | C++: DGMatchUI.cpp:206,265,309 hand buttons SoundFocus |
| `SE_Footstep.wav` | `/Game/Bacchus/Audio/SE/Footstep` | unknown | C++: DGSearch.cpp dynamic footstep SE prefix |
| `SE_Footstep_Bar_L.wav` | `/Game/Bacchus/Audio/SE/Footstep_Bar_L` | unknown | C++: DGSearch.cpp:81 dynamic SE (original path SE/Footstep/Footstep_Bar_L) |
| `SE_Footstep_Bar_R.wav` | `/Game/Bacchus/Audio/SE/Footstep_Bar_R` | unknown | C++: DGSearch.cpp:81 dynamic SE (original path SE/Footstep/Footstep_Bar_R) |
| `SE_Footstep_Outside.wav` | `/Game/Bacchus/Audio/SE/Footstep_Outside` | one-shot/loop | Scripts.json:CS_EVENT_END02_00:PlaySE |
| `SE_Footstep_Toilet_L.wav` | `/Game/Bacchus/Audio/SE/Footstep_Toilet_L` | unknown | C++: DGSearch.cpp:81 dynamic SE (original path SE/Footstep/Footstep_Toilet_L) |
| `SE_Footstep_Toilet_R.wav` | `/Game/Bacchus/Audio/SE/Footstep_Toilet_R` | unknown | C++: DGSearch.cpp:81 dynamic SE (original path SE/Footstep/Footstep_Toilet_R) |
| `SE_Framein.wav` | `/Game/Bacchus/Audio/SE/Framein` | unknown | C++: DGMatch.cpp:457 |
| `SE_GainCoins.wav` | `/Game/Bacchus/Audio/SE/GainCoins` | unknown | C++: DGMatch.cpp:225 etc. |
| `SE_GainTP.wav` | `/Game/Bacchus/Audio/SE/GainTP` | unknown | C++: DGMatchUI.cpp |
| `SE_JudgeBottleSlotin.wav` | `/Game/Bacchus/Audio/SE/JudgeBottleSlotin` | unknown | C++: DGMatch.cpp:440,443 |
| `SE_JustLocked.wav` | `/Game/Bacchus/Audio/SE/JustLocked` | one-shot/loop | Scripts.json:CS_EVENT_000_00:PlaySE |
| `SE_KeyPuke.wav` | `/Game/Bacchus/Audio/SE/KeyPuke` | one-shot/loop | Scripts.json:CS_EVENT_END03_00:PlaySE, Scripts.json:CS_Search_GetKey_Gold:PlaySE, Scripts.json:CS_Search_GetKey_Silver:PlaySE |
| `SE_KeyReveal.wav` | `/Game/Bacchus/Audio/SE/KeyReveal` | one-shot/loop | Scripts.json:CS_EVENT_110_00:PlaySE, Scripts.json:CS_EVENT_GoddessFragment_00:PlaySE, Scripts.json:CS_Search_GetKey_Gold:PlaySE (+1 more) |
| `SE_Kiss.wav` | `/Game/Bacchus/Audio/SE/Kiss` | one-shot/loop | Scripts.json:CS_EVENT_090_00:PlaySE, Scripts.json:CS_EVENT_100_00:PlaySE |
| `SE_LEVEL4_OVERKILL_PUKE_SE.wav` | `/Game/Bacchus/Audio/SE/LEVEL4_OVERKILL_PUKE_SE` | one-shot/loop | Scripts.json:CS_Battle_Win:PlaySE, Scripts.json:CS_EVENT_230_00:PlaySE, Scripts.json:CS_EVENT_CHALLENGE_100_00:PlaySE |
| `SE_LevelCountUp.wav` | `/Game/Bacchus/Audio/SE/LevelCountUp` | unknown | C++: DGMatch.cpp growth |
| `SE_LevelUp.wav` | `/Game/Bacchus/Audio/SE/LevelUp` | unknown | C++: DGMatch.cpp growth |
| `SE_LightOn.wav` | `/Game/Bacchus/Audio/SE/LightOn` | one-shot/loop | Scripts.json:CS_EVENT_000_01:PlaySE |
| `SE_LoseCoins.wav` | `/Game/Bacchus/Audio/SE/LoseCoins` | unknown | C++: DGMatch.cpp:222 etc. |
| `SE_Memo_Open.wav` | `/Game/Bacchus/Audio/SE/Memo_Open` | one-shot/loop | C++: DGMenus.cpp / WB_TipsList OpenEntrySound, Scripts.json:CS_Search_Rabbit:PlaySE, wb/WB_TipsList.json:OpenEntrySound |
| `SE_MoveSlider.wav` | `/Game/Bacchus/Audio/SE/MoveSlider` | unknown | C++: DGMenus.cpp:249,259,267 volume/option rows, wb/WB_Setting_VolumeRow.json:ValueChangedSound |
| `SE_OpenBarDoor_Entrance.wav` | `/Game/Bacchus/Audio/SE/OpenBarDoor_Entrance` | one-shot/loop | Scripts.json:CS_EVENT_END02_00:PlaySE, Scripts.json:CS_Search_DoorToBar:PlaySE |
| `SE_OpenFamDoor.wav` | `/Game/Bacchus/Audio/SE/OpenFamDoor` | one-shot/loop | Scripts.json:CS_EVENT_090_00:PlaySE, Scripts.json:CS_Search_FamRoomExit:PlaySE |
| `SE_OpenInfoPanel.wav` | `/Game/Bacchus/Audio/SE/OpenInfoPanel` | unknown | C++: DGMatch.cpp / DGMatchUI.cpp / DGMenus.cpp / DGSearch.cpp |
| `SE_OpenMenu.wav` | `/Game/Bacchus/Audio/SE/OpenMenu` | unknown | C++: DGMenus.cpp:505 game menu open |
| `SE_OpenToiletDoor.wav` | `/Game/Bacchus/Audio/SE/OpenToiletDoor` | one-shot/loop | Scripts.json:CS_Search_DoorToBar:PlaySE |
| `SE_Opendialog.wav` | `/Game/Bacchus/Audio/SE/Opendialog` | unknown | C++: DGMenus.cpp:460 difficulty / WB open-sound screens, wb/WB_Credits.json:OpenSound, wb/WB_DifficultySelect.json:OpenSound (+1 more) |
| `SE_PaperPuke.wav` | `/Game/Bacchus/Audio/SE/PaperPuke` | one-shot/loop | Scripts.json:CS_EVENT_END02_00:PlaySE |
| `SE_PlayerVomit.wav` | `/Game/Bacchus/Audio/SE/PlayerVomit` | one-shot/loop | Scripts.json:CS_EVENT_020_Vomit:PlaySE |
| `SE_PlayerVomit_Toilet.wav` | `/Game/Bacchus/Audio/SE/PlayerVomit_Toilet` | unknown | C++: DGSearch.cpp:497 |
| `SE_Playerlimit.wav` | `/Game/Bacchus/Audio/SE/Playerlimit` | one-shot/loop | C++: DGMatch.cpp:443, Scripts.json:CS_EVENT_020_00:PlaySE, Scripts.json:CS_EVENT_END06_00:PlaySE (+1 more) |
| `SE_PutGlass.wav` | `/Game/Bacchus/Audio/SE/PutGlass` | one-shot/loop | C++: DGMatch.cpp:228 / script PlaySE, Scripts.json:CS_EVENT_000_01:PlaySE |
| `SE_RackDown.wav` | `/Game/Bacchus/Audio/SE/RackDown` | unknown | C++: DGMatch.cpp bottles |
| `SE_RewardKey.wav` | `/Game/Bacchus/Audio/SE/RewardKey` | unknown | C++: DGScript.cpp |
| `SE_RotateBoard.wav` | `/Game/Bacchus/Audio/SE/RotateBoard` | unknown | C++: DGMatchUI.cpp |
| `SE_RoundCountUp.wav` | `/Game/Bacchus/Audio/SE/RoundCountUp` | unknown | C++: DGMatchUI.cpp / DGScript alias MainGame_Board_Count_Up |
| `SE_RoundStart.wav` | `/Game/Bacchus/Audio/SE/RoundStart` | unknown | C++: DGMatchUI.cpp |
| `SE_SealFemme.wav` | `/Game/Bacchus/Audio/SE/SealFemme` | one-shot/loop | Scripts.json:CS_EVENT_END09_00:PlaySE |
| `SE_SearchFocus.wav` | `/Game/Bacchus/Audio/SE/SearchFocus` | unknown | C++: DGSearch.cpp / DGStage.cpp:122 FocusGlass variant |
| `SE_SelectGlass.wav` | `/Game/Bacchus/Audio/SE/SelectGlass` | unknown | C++: DGMatch.cpp:414 Femme glass / DGMatchUI.cpp |
| `SE_SitDown.wav` | `/Game/Bacchus/Audio/SE/SitDown` | one-shot/loop | Scripts.json:CS_EVENT_000_01:PlaySE, Scripts.json:CS_Serach_ConfirmFinishSearch:PlaySE |
| `SE_SoulAura_Loop.wav` | `/Game/Bacchus/Audio/SE/SoulAura_Loop` | unknown | C++: DGSearch.cpp:468 named loop SoulLoop |
| `SE_Soul_Confess.wav` | `/Game/Bacchus/Audio/SE/Soul_Confess` | one-shot/loop | Scripts.json:CS_Search_AcquireSoul:PlaySE |
| `SE_Soul_Gain.wav` | `/Game/Bacchus/Audio/SE/Soul_Gain` | one-shot/loop | Scripts.json:CS_Search_AcquireSoul:PlaySE |
| `SE_Soul_Interact.wav` | `/Game/Bacchus/Audio/SE/Soul_Interact` | unknown | C++: DGSearch.cpp |
| `SE_SpecialBottleApper.wav` | `/Game/Bacchus/Audio/SE/SpecialBottleApper` | unknown | C++: DGMatch.cpp:206 bottles |
| `SE_StatUp.wav` | `/Game/Bacchus/Audio/SE/StatUp` | unknown | C++: DGMatch.cpp growth |
| `SE_SwitchPhase.wav` | `/Game/Bacchus/Audio/SE/SwitchPhase` | unknown | C++: DGMatch.cpp:125 match start / DGSearch.cpp:172 phase change |
| `SE_SwitchTab.wav` | `/Game/Bacchus/Audio/SE/SwitchTab` | unknown | C++: DGMenus.cpp settings tabs (WB_Setting_TabButton PressedSlateSound), wb/WB_Setting_TabButton.json:PressedSlateSound |
| `SE_TOILET_STAIRS.wav` | `/Game/Bacchus/Audio/SE/TOILET_STAIRS` | one-shot/loop | Scripts.json:CS_Search_DoorToBar:PlaySE |
| `SE_T_PLAYER_PUKEYKISS_A_SE.wav` | `/Game/Bacchus/Audio/SE/T_PLAYER_PUKEYKISS_A_SE` | one-shot/loop | Scripts.json:CS_Trick_PukeyKiss:PlaySE |
| `SE_T_PRERENDER_PAINFUL.wav` | `/Game/Bacchus/Audio/SE/T_PRERENDER_PAINFUL` | one-shot/loop | Scripts.json:CS_EVENT_200_00:PlaySE |
| `SE_T_PRERENDER_PUKEY.wav` | `/Game/Bacchus/Audio/SE/T_PRERENDER_PUKEY` | one-shot/loop | Scripts.json:CS_EVENT_200_00:PlaySE |
| `SE_T_PRERENDER_PUKEY_CORRIDO.wav` | `/Game/Bacchus/Audio/SE/T_PRERENDER_PUKEY_CORRIDO` | one-shot/loop | Scripts.json:CS_EVENT_END03_00:PlaySE |
| `SE_T_PRERENDER_PUNISHMENT.wav` | `/Game/Bacchus/Audio/SE/T_PRERENDER_PUNISHMENT` | one-shot/loop | Scripts.json:CS_Search_GetKey_Gold:PlaySE |
| `SE_T_PRERENDER_TOILET_STAIRS_DEATH.wav` | `/Game/Bacchus/Audio/SE/T_PRERENDER_TOILET_STAIRS_DEATH` | one-shot/loop | Scripts.json:CS_EVENT_END05_00:PlaySE |
| `SE_TakeTrickCard.wav` | `/Game/Bacchus/Audio/SE/TakeTrickCard` | unknown | C++: DGMatch.cpp:469 |
| `SE_TextNext.wav` | `/Game/Bacchus/Audio/SE/TextNext` | unknown | C++: DGScript.cpp:340 dialogue advance |
| `SE_TextType_SOUL.wav` | `/Game/Bacchus/Audio/SE/TextType_SOUL` | unknown | C++: DGSearch.cpp:462 (named SoulType) |
| `SE_TrickCardError.wav` | `/Game/Bacchus/Audio/SE/TrickCardError` | unknown | C++: DGMatchUI.cpp / DGMatch cards |
| `SE_TrickCardServe.wav` | `/Game/Bacchus/Audio/SE/TrickCardServe` | unknown | C++: DGMatch.cpp:461 |
| `SE_TrickCardVanish.wav` | `/Game/Bacchus/Audio/SE/TrickCardVanish` | one-shot/loop | Scripts.json:CS_Search_Rabbit:PlaySE |
| `SE_TrickCard_Lost.wav` | `/Game/Bacchus/Audio/SE/TrickCard_Lost` | unknown | C++: DGMatchUI.cpp discard / WB_MainGame_BeforeStart_V2, wb/WB_MainGame_BeforeStart_V2.json:DiscardBurnSound |
| `SE_Trick_Bell.wav` | `/Game/Bacchus/Audio/SE/Trick_Bell` | one-shot/loop | Scripts.json:CS_Trick_MadnessBell:PlaySE |
| `SE_Trick_Breakthrough_Shatter.wav` | `/Game/Bacchus/Audio/SE/Trick_Breakthrough_Shatter` | one-shot/loop | C++: DGMatch.cpp card break, Scripts.json:CS_EVENT_230_00:PlaySE |
| `SE_Trick_Check_Ignite.wav` | `/Game/Bacchus/Audio/SE/Trick_Check_Ignite` | unknown | C++: DGMatch.cpp:292 OpenGlass |
| `SE_Trick_DemonBlessing.wav` | `/Game/Bacchus/Audio/SE/Trick_DemonBlessing` | one-shot/loop | Scripts.json:CS_Trick_DemonBlessing:PlaySE |
| `SE_Trick_DemonBlessing_Effect.wav` | `/Game/Bacchus/Audio/SE/Trick_DemonBlessing_Effect` | unknown | C++: DGMatch.cpp:296 |
| `SE_Trick_Doping.wav` | `/Game/Bacchus/Audio/SE/Trick_Doping` | one-shot/loop | Scripts.json:CS_Trick_Doping:PlaySE |
| `SE_Trick_Hammer.wav` | `/Game/Bacchus/Audio/SE/Trick_Hammer` | one-shot/loop | C++: DGMatch.cpp card break, Scripts.json:CS_Trick_Breakthrough:PlaySE |
| `SE_Trick_HeavenHell_Spirytus.wav` | `/Game/Bacchus/Audio/SE/Trick_HeavenHell_Spirytus` | unknown | C++: DGMatch.cpp:309 OpenGlass |
| `SE_Trick_HeavenHell_Water.wav` | `/Game/Bacchus/Audio/SE/Trick_HeavenHell_Water` | unknown | C++: DGMatch.cpp:309 OpenGlass |
| `SE_Trick_IcePick.wav` | `/Game/Bacchus/Audio/SE/Trick_IcePick` | one-shot/loop | Scripts.json:CS_EVENT_END06_00:PlaySE, Scripts.json:CS_Trick_CoolDown:PlaySE |
| `SE_Trick_Lighter.wav` | `/Game/Bacchus/Audio/SE/Trick_Lighter` | one-shot/loop | Scripts.json:CS_Trick_Check:PlaySE |
| `SE_Trick_MadnessBell_Fail.wav` | `/Game/Bacchus/Audio/SE/Trick_MadnessBell_Fail` | one-shot/loop | C++: DGMatch.cpp bell fail, Scripts.json:CS_Trick_MadnessBell_Reaction:PlaySE |
| `SE_Trick_ResetShot.wav` | `/Game/Bacchus/Audio/SE/Trick_ResetShot` | one-shot/loop | Scripts.json:CS_Trick_ResetShot:PlaySE |
| `SE_Trick_TwoHand.wav` | `/Game/Bacchus/Audio/SE/Trick_TwoHand` | one-shot/loop | Scripts.json:CS_Trick_TwoHand:PlaySE |
| `SE_UnlockBarDoor.wav` | `/Game/Bacchus/Audio/SE/UnlockBarDoor` | one-shot/loop | Scripts.json:CS_EVENT_END02_00:PlaySE |
| `SE_YourMemoOpen.wav` | `/Game/Bacchus/Audio/SE/YourMemoOpen` | one-shot/loop | Scripts.json:CS_EVENT_END02_00:PlaySE |
| `SE_bgm020_1.wav` | `/Game/Bacchus/Audio/SE/bgm020-1 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_01.json:Sound |
| `SE_bgm020_2.wav` | `/Game/Bacchus/Audio/SE/bgm020-2 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_01.json:Sound |
| `SE_bgm020_4.wav` | `/Game/Bacchus/Audio/SE/bgm020-4 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_01.json:Sound |
| `SE_bgm030_1.wav` | `/Game/Bacchus/Audio/SE/bgm030-1 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_02.json:Sound |
| `SE_bgm030_2.wav` | `/Game/Bacchus/Audio/SE/bgm030-2 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_02.json:Sound |
| `SE_bgm030_4.wav` | `/Game/Bacchus/Audio/SE/bgm030-4 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_02.json:Sound |
| `SE_bgm040_1.wav` | `/Game/Bacchus/Audio/SE/bgm040-1 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_03.json:Sound |
| `SE_bgm040_2.wav` | `/Game/Bacchus/Audio/SE/bgm040-2 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_03.json:Sound |
| `SE_bgm040_4.wav` | `/Game/Bacchus/Audio/SE/bgm040-4 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_03.json:Sound |
| `SE_bgm050_1.wav` | `/Game/Bacchus/Audio/SE/bgm050-1 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_04.json:Sound |
| `SE_bgm050_2.wav` | `/Game/Bacchus/Audio/SE/bgm050-2 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_04.json:Sound |
| `SE_bgm050_4.wav` | `/Game/Bacchus/Audio/SE/bgm050-4 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_04.json:Sound |
| `SE_bgm060_1.wav` | `/Game/Bacchus/Audio/SE/bgm060_1 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_05.json:Sound |
| `SE_bgm060_2.wav` | `/Game/Bacchus/Audio/SE/bgm060_2 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_05.json:Sound |
| `SE_bgm060_4.wav` | `/Game/Bacchus/Audio/SE/bgm060_4 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_05.json:Sound |
| `SE_bgm070.wav` | `/Game/Bacchus/Audio/SE/bgm070 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_01.json:SearchBGM |
| `SE_bgm080.wav` | `/Game/Bacchus/Audio/SE/bgm080 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_02.json:SearchBGM |
| `SE_bgm090.wav` | `/Game/Bacchus/Audio/SE/bgm090 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_03.json:SearchBGM |
| `SE_bgm100.wav` | `/Game/Bacchus/Audio/SE/bgm100 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_04.json:SearchBGM |
| `SE_bgm140.wav` | `/Game/Bacchus/Audio/SE/bgm140 (lookup order SE/Voice/ME/BGM)` | unknown | Game/Gameplay/MainGame/Level/DA_GameLevel_05.json:SearchBGM |

### Voice (653 cues)

| Output file (`Resources/audio/`) | Original asset path | Kind | Evidence |
|---|---|---|---|
| `Voice_BAR_F_NEXTBATTLE_PHASE000_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_NEXTBATTLE_PHASE000_000` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue, Scripts.json:CS_Search_FamTalk_Normal:Dialogue |
| `Voice_BAR_F_NEXTBATTLE_PHASE000_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_NEXTBATTLE_PHASE000_010` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue, Scripts.json:CS_Search_FamTalk_Normal:Dialogue |
| `Voice_BAR_F_NEXTBATTLE_PHASE000_020.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_NEXTBATTLE_PHASE000_020` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue, Scripts.json:CS_Search_FamTalk_Normal:Dialogue |
| `Voice_BAR_F_NEXTBATTLE_PHASE000_030.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_NEXTBATTLE_PHASE000_030` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue, Scripts.json:CS_Search_FamTalk_Normal:Dialogue |
| `Voice_BAR_F_NEXTBATTLE_PHASE000_040.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_NEXTBATTLE_PHASE000_040` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue, Scripts.json:CS_Search_FamTalk_Normal:Dialogue |
| `Voice_BAR_F_NEXTBATTLE_PHASE000_050.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_NEXTBATTLE_PHASE000_050` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue, Scripts.json:CS_Search_FamTalk_Normal:Dialogue |
| `Voice_BAR_F_NEXTBATTLE_PHASE000_060.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_NEXTBATTLE_PHASE000_060` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue, Scripts.json:CS_Search_FamTalk_Normal:Dialogue |
| `Voice_BAR_F_NEXTBATTLE_PHASE000_070.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_NEXTBATTLE_PHASE000_070` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue, Scripts.json:CS_Search_FamTalk_Normal:Dialogue |
| `Voice_BAR_F_NEXTBATTLE_PHASE000_080.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_NEXTBATTLE_PHASE000_080` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue, Scripts.json:CS_Search_FamTalk_Normal:Dialogue |
| `Voice_BAR_F_NEXTBATTLE_PHASE000_090.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_NEXTBATTLE_PHASE000_090` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue, Scripts.json:CS_Search_FamTalk_Normal:Dialogue |
| `Voice_BAR_F_NEXTBATTLE_PHASE000_110.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_NEXTBATTLE_PHASE000_110` | voice line | Scripts.json:CS_Search_FamRoomDoor:Dialogue |
| `Voice_BAR_F_NEXTBATTLE_PHASE000_120.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_NEXTBATTLE_PHASE000_120` | voice line | Scripts.json:CS_Search_FamRoomDoor:Dialogue |
| `Voice_BAR_F_NEXTBATTLE_PHASE000_130.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_NEXTBATTLE_PHASE000_130` | voice line | Scripts.json:CS_Search_FamRoomDoor:Dialogue |
| `Voice_BAR_F_START000_PHASE000_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START000_PHASE000_000` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START000_PHASE000_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START000_PHASE000_010` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START000_PHASE000_020.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START000_PHASE000_020` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START000_PHASE000_030.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START000_PHASE000_030` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START000_PHASE000_040.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START000_PHASE000_040` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START000_PHASE000_050.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START000_PHASE000_050` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START000_PHASE000_060.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START000_PHASE000_060` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START000_PHASE000_070.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START000_PHASE000_070` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START000_PHASE000_080.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START000_PHASE000_080` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START000_PHASE000_090.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START000_PHASE000_090` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START000_PHASE000_100.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START000_PHASE000_100` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START010_PHASE000_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START010_PHASE000_000` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START010_PHASE000_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START010_PHASE000_010` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START010_PHASE000_020.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START010_PHASE000_020` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START010_PHASE000_030.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START010_PHASE000_030` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START010_PHASE000_040.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START010_PHASE000_040` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START010_PHASE000_050.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START010_PHASE000_050` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_F_START010_PHASE000_060.wav` | `/Game/Bacchus/Audio/Voice/BAR_F_START010_PHASE000_060` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_000_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_000_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_000_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_000_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_010_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_010_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_010_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_010_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_020_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_020_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_020_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_020_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_030_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_030_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_030_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_030_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_040_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_040_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_040_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_040_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_080_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_080_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_080_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_080_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_081_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_081_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_081_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_081_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_082_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_082_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_082_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_082_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_083_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_083_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_083_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_083_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_084_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_084_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_084_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_084_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_085_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_085_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_085_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_085_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_086_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_086_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_086_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_086_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_087_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_087_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_087_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_087_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_088_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_088_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_088_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_088_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_089_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_089_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_089_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_089_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_090_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_090_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_090_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_090_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_091_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_091_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_091_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_091_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_092_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_092_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_092_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_092_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_093_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_093_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_093_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_093_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_094_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_094_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_094_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_094_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_095_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_095_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_095_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_095_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_096_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_096_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_096_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_096_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_097_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_097_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_097_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_097_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_099_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_099_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_099_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_099_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_100_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_100_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_100_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_100_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_101_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_101_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_101_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_101_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_103_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_103_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_CHALLENGE_103_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_CHALLENGE_103_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_000_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_000_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_000_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_000_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_010_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_010_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_010_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_010_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_020_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_020_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_020_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_020_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_030_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_030_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_030_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_030_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_040_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_040_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_040_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_040_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_050_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_050_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_050_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_050_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_060_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_060_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_060_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_060_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_070_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_070_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_070_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_070_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_080_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_080_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_080_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_080_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_090_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_090_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_090_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_090_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_100_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_100_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_100_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_100_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_110_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_110_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_110_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_110_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_120_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_120_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_120_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_120_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_130_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_130_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_130_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_130_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_140_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_140_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_140_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_140_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_150_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_150_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_150_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_150_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_160_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_160_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_160_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_160_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_170_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_170_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_170_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_170_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_180_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_180_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_180_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_180_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_190_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_190_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_190_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_190_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_200_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_200_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_200_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_200_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_210_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_210_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_210_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_210_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_220_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_220_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_220_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_220_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_230_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_230_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_230_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_230_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_240_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_240_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_240_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_240_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_250_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_250_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE000_250_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE000_250_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_000_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_000_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_000_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_000_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_010_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_010_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_010_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_010_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_020_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_020_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_020_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_020_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_030_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_030_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_030_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_030_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_040_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_040_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_040_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_040_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_050_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_050_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_050_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_050_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_060_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_060_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_060_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_060_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_070_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_070_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_070_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_070_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_080_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_080_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_080_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_080_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_090_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_090_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_090_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_090_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_100_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_100_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_100_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_100_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_110_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_110_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_110_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_110_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_120_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_120_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_120_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_120_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_130_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_130_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_130_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_130_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_140_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_140_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_140_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_140_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_150_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_150_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_150_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_150_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_160_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_160_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_160_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_160_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_170_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_170_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_170_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_170_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_180_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_180_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE010_180_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE010_180_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_000_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_000_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_000_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_000_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_010_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_010_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_010_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_010_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_020_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_020_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_020_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_020_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_030_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_030_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_030_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_030_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_040_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_040_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_040_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_040_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_050_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_050_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_050_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_050_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_060_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_060_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_060_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_060_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_070_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_070_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_070_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_070_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_080_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_080_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_080_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_080_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_090_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_090_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_090_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_090_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_100_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_100_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_100_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_100_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_110_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_110_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_110_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_110_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_120_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_120_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_120_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_120_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_130_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_130_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_130_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_130_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_140_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_140_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE020_140_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE020_140_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_000_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_000_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_000_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_000_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_010_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_010_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_010_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_010_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_020_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_020_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_020_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_020_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_030_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_030_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_030_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_030_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_040_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_040_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_040_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_040_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_050_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_050_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_050_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_050_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_060_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_060_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_060_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_060_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_070_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_070_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_070_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_070_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_080_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_080_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_080_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_080_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_090_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_090_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_090_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_090_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_100_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_100_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_100_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_100_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_110_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_110_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_110_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_110_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_120_000.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_120_000` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BAR_TALK_PHASE030_120_010.wav` | `/Game/Bacchus/Audio/Voice/BAR_TALK_PHASE030_120_010` | voice line | Scripts.json:CS_Search_BarDrinkTalk:Dialogue |
| `Voice_BATTLE_B-CANCEL_PHASE000_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CANCEL_PHASE000_000` | voice line | Scripts.json:CS_Battle_Bottle_Cancel:Dialogue |
| `Voice_BATTLE_B-CANCEL_PHASE000_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CANCEL_PHASE000_010` | voice line | Scripts.json:CS_Battle_Bottle_Cancel:Dialogue, Scripts.json:CS_Search_FamTalk_Normal:Dialogue |
| `Voice_BATTLE_B-CANCEL_PHASE000_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CANCEL_PHASE000_020` | voice line | Scripts.json:CS_Battle_Bottle_Cancel:Dialogue |
| `Voice_BATTLE_B-CANCEL_PHASE000_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CANCEL_PHASE000_030` | voice line | Scripts.json:CS_Battle_Bottle_Cancel:Dialogue |
| `Voice_BATTLE_B-CANCEL_PHASE020_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CANCEL_PHASE020_000` | voice line | Scripts.json:CS_Battle_Bottle_Cancel:Dialogue |
| `Voice_BATTLE_B-CANCEL_PHASE020_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CANCEL_PHASE020_010` | voice line | Scripts.json:CS_Battle_Bottle_Cancel:Dialogue |
| `Voice_BATTLE_B-CANCEL_PHASE020_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CANCEL_PHASE020_020` | voice line | Scripts.json:CS_Battle_Bottle_Cancel:Dialogue |
| `Voice_BATTLE_B-CANCEL_PHASE020_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CANCEL_PHASE020_030` | voice line | Scripts.json:CS_Battle_Bottle_Cancel:Dialogue |
| `Voice_BATTLE_B-CANCEL_PHASE040_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CANCEL_PHASE040_000` | voice line | Scripts.json:CS_Battle_Bottle_Cancel:Dialogue |
| `Voice_BATTLE_B-CANCEL_PHASE040_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CANCEL_PHASE040_010` | voice line | Scripts.json:CS_Battle_Bottle_Cancel:Dialogue |
| `Voice_BATTLE_B-CANCEL_PHASE040_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CANCEL_PHASE040_020` | voice line | Scripts.json:CS_Battle_Bottle_Cancel:Dialogue |
| `Voice_BATTLE_B-CANCEL_PHASE040_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CANCEL_PHASE040_030` | voice line | Scripts.json:CS_Battle_Bottle_Cancel:Dialogue |
| `Voice_BATTLE_B-CANCEL_PHASE040_040.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CANCEL_PHASE040_040` | voice line | Scripts.json:CS_Battle_Bottle_Cancel:Dialogue |
| `Voice_BATTLE_B-CANCEL_PHASE040_050.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CANCEL_PHASE040_050` | voice line | Scripts.json:CS_Battle_Bottle_Cancel:Dialogue |
| `Voice_BATTLE_B-CHOICE_PHASE000_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CHOICE_PHASE000_000` | voice line | Scripts.json:CS_Battle_Glass_Wait_Select:Dialogue |
| `Voice_BATTLE_B-CHOICE_PHASE000_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CHOICE_PHASE000_010` | voice line | Scripts.json:CS_Battle_Glass_Wait_Select:Dialogue |
| `Voice_BATTLE_B-CHOICE_PHASE000_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CHOICE_PHASE000_020` | voice line | Scripts.json:CS_Battle_Glass_Wait_Select:Dialogue |
| `Voice_BATTLE_B-CHOICE_PHASE000_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CHOICE_PHASE000_030` | voice line | Scripts.json:CS_Battle_Glass_Wait_Select:Dialogue |
| `Voice_BATTLE_B-CHOICE_PHASE000_040.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CHOICE_PHASE000_040` | voice line | Scripts.json:CS_Battle_Glass_Wait_Select:Dialogue |
| `Voice_BATTLE_B-CHOICE_PHASE000_050.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CHOICE_PHASE000_050` | voice line | Scripts.json:CS_Battle_Glass_Wait_Select:Dialogue |
| `Voice_BATTLE_B-CONFIRM_PHASE000_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CONFIRM_PHASE000_000` | voice line | Scripts.json:CS_Battle_Bottle_Confirm:Dialogue |
| `Voice_BATTLE_B-CONFIRM_PHASE000_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CONFIRM_PHASE000_010` | voice line | Scripts.json:CS_Battle_Bottle_Confirm:Dialogue |
| `Voice_BATTLE_B-CONFIRM_PHASE000_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CONFIRM_PHASE000_020` | voice line | Scripts.json:CS_Battle_Bottle_Confirm:Dialogue |
| `Voice_BATTLE_B-CONFIRM_PHASE000_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CONFIRM_PHASE000_030` | voice line | Scripts.json:CS_Battle_Bottle_Confirm:Dialogue |
| `Voice_BATTLE_B-CONFIRM_PHASE020_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CONFIRM_PHASE020_000` | voice line | Scripts.json:CS_Battle_Bottle_Confirm:Dialogue |
| `Voice_BATTLE_B-CONFIRM_PHASE020_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CONFIRM_PHASE020_010` | voice line | Scripts.json:CS_Battle_Bottle_Confirm:Dialogue |
| `Voice_BATTLE_B-CONFIRM_PHASE020_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CONFIRM_PHASE020_020` | voice line | Scripts.json:CS_Battle_Bottle_Confirm:Dialogue |
| `Voice_BATTLE_B-CONFIRM_PHASE020_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CONFIRM_PHASE020_030` | voice line | Scripts.json:CS_Battle_Bottle_Confirm:Dialogue |
| `Voice_BATTLE_B-CONFIRM_PHASE040_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CONFIRM_PHASE040_000` | voice line | Scripts.json:CS_Battle_Bottle_Confirm:Dialogue |
| `Voice_BATTLE_B-CONFIRM_PHASE040_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CONFIRM_PHASE040_010` | voice line | Scripts.json:CS_Battle_Bottle_Confirm:Dialogue |
| `Voice_BATTLE_B-CONFIRM_PHASE040_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CONFIRM_PHASE040_020` | voice line | Scripts.json:CS_Battle_Bottle_Confirm:Dialogue |
| `Voice_BATTLE_B-CONFIRM_PHASE040_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CONFIRM_PHASE040_030` | voice line | Scripts.json:CS_Battle_Bottle_Confirm:Dialogue |
| `Voice_BATTLE_B-CONFIRM_PHASE040_040.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CONFIRM_PHASE040_040` | voice line | Scripts.json:CS_Battle_Bottle_Confirm:Dialogue |
| `Voice_BATTLE_B-CONFIRM_PHASE040_050.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_B-CONFIRM_PHASE040_050` | voice line | Scripts.json:CS_Battle_Bottle_Confirm:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_000` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_010` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_020` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_030` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_040.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_040` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_100.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_100` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_110.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_110` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_120.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_120` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_130.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_130` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_140.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_140` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_200.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_200` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_210.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_210` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_220.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_220` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_230.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_230` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_240.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_240` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_400.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_400` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_410.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_410` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_420.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_420` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_430.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_430` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_440.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_440` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_450.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_450` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_460.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_460` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_470.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_470` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_480.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_480` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE000_490.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE000_490` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE010_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE010_000` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE010_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE010_010` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE010_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE010_020` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE020_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE020_000` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE020_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE020_010` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE020_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE020_020` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE020_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE020_030` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE030_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE030_000` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE030_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE030_010` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE030_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE030_020` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE030_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE030_030` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE040_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE040_000` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE040_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE040_010` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE040_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE040_020` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE040_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE040_030` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE040_040.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE040_040` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE040_100.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE040_100` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE040_110.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE040_110` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE040_120.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE040_120` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE040_130.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE040_130` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_BOTTLE_PHASE040_140.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_BOTTLE_PHASE040_140` | voice line | Scripts.json:CS_Battle_Bottle_Wait_Select:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE000_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE000_000` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue, Scripts.json:CS_Search_BarDrink_CheersVoice:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE000_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE000_010` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue, Scripts.json:CS_Search_BarDrink_CheersVoice:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE000_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE000_020` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue, Scripts.json:CS_Search_BarDrink_CheersVoice:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE000_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE000_030` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE000_040.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE000_040` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE020_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE020_000` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE020_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE020_010` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE020_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE020_020` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE020_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE020_030` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE020_040.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE020_040` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE020_050.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE020_050` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE040_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE040_000` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE040_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE040_010` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE040_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE040_020` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE040_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE040_030` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE040_040.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE040_040` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue, Scripts.json:CS_Search_BarDrink_CheersVoice:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE040_050.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE040_050` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue, Scripts.json:CS_Search_BarDrink_CheersVoice:Dialogue |
| `Voice_BATTLE_CHEERS_PHASE999_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_CHEERS_PHASE999_000` | voice line | Scripts.json:CS_Battle_Cheers:Dialogue |
| `Voice_BATTLE_D-HIGH_PHASE000_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-HIGH_PHASE000_000` | voice line | Scripts.json:CS_Battle_Drink_High:Dialogue, Scripts.json:CS_FamAnim_Drink_Final_C_00:Dialogue |
| `Voice_BATTLE_D-HIGH_PHASE000_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-HIGH_PHASE000_010` | voice line | Scripts.json:CS_Battle_Drink_High:Dialogue |
| `Voice_BATTLE_D-HIGH_PHASE000_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-HIGH_PHASE000_020` | voice line | Scripts.json:CS_Battle_Drink_High:Dialogue, Scripts.json:CS_Search_BarDrink_DrinkVoice:Dialogue |
| `Voice_BATTLE_D-HIGH_PHASE000_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-HIGH_PHASE000_030` | voice line | Scripts.json:CS_Battle_Drink_High:Dialogue, Scripts.json:CS_Search_BarDrink_DrinkVoice:Dialogue |
| `Voice_BATTLE_D-HIGH_PHASE000_040.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-HIGH_PHASE000_040` | voice line | Scripts.json:CS_Battle_Drink_High:Dialogue |
| `Voice_BATTLE_D-HIGH_PHASE040_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-HIGH_PHASE040_000` | voice line | Scripts.json:CS_Battle_Drink_High:Dialogue |
| `Voice_BATTLE_D-HIGH_PHASE040_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-HIGH_PHASE040_010` | voice line | Scripts.json:CS_Battle_Drink_High:Dialogue |
| `Voice_BATTLE_D-HIGH_PHASE040_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-HIGH_PHASE040_020` | voice line | Scripts.json:CS_Battle_Drink_High:Dialogue, Scripts.json:CS_Search_BarDrink_DrinkVoice:Dialogue |
| `Voice_BATTLE_D-HIGH_PHASE040_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-HIGH_PHASE040_030` | voice line | Scripts.json:CS_Battle_Drink_High:Dialogue, Scripts.json:CS_Search_BarDrink_DrinkVoice:Dialogue |
| `Voice_BATTLE_D-HIGH_PHASE040_040.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-HIGH_PHASE040_040` | voice line | Scripts.json:CS_Battle_Drink_High:Dialogue |
| `Voice_BATTLE_D-HIGH_PHASE040_050.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-HIGH_PHASE040_050` | voice line | Scripts.json:CS_Battle_Drink_High:Dialogue |
| `Voice_BATTLE_D-LOW_PHASE000_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-LOW_PHASE000_000` | voice line | Scripts.json:CS_Battle_Drink_Low:Dialogue |
| `Voice_BATTLE_D-LOW_PHASE000_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-LOW_PHASE000_010` | voice line | Scripts.json:CS_Battle_Drink_Low:Dialogue |
| `Voice_BATTLE_D-LOW_PHASE000_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-LOW_PHASE000_020` | voice line | Scripts.json:CS_Battle_Drink_Low:Dialogue |
| `Voice_BATTLE_D-LOW_PHASE000_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-LOW_PHASE000_030` | voice line | Scripts.json:CS_Battle_Drink_Low:Dialogue |
| `Voice_BATTLE_D-LOW_PHASE040_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-LOW_PHASE040_000` | voice line | Scripts.json:CS_Battle_Drink_Low:Dialogue |
| `Voice_BATTLE_D-LOW_PHASE040_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-LOW_PHASE040_010` | voice line | Scripts.json:CS_Battle_Drink_Low:Dialogue |
| `Voice_BATTLE_D-LOW_PHASE040_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-LOW_PHASE040_020` | voice line | Scripts.json:CS_Battle_Drink_Low:Dialogue |
| `Voice_BATTLE_D-LOW_PHASE040_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-LOW_PHASE040_030` | voice line | Scripts.json:CS_Battle_Drink_Low:Dialogue |
| `Voice_BATTLE_D-TRICK_PHASE000_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-TRICK_PHASE000_000` | voice line | Scripts.json:CS_Battle_Trick_Wait_Select:Dialogue |
| `Voice_BATTLE_D-TRICK_PHASE000_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-TRICK_PHASE000_010` | voice line | Scripts.json:CS_Battle_Trick_Wait_Select:Dialogue |
| `Voice_BATTLE_D-TRICK_PHASE000_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-TRICK_PHASE000_020` | voice line | Scripts.json:CS_Battle_Trick_Wait_Select:Dialogue |
| `Voice_BATTLE_D-TRICK_PHASE000_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-TRICK_PHASE000_030` | voice line | Scripts.json:CS_Battle_Trick_Wait_Select:Dialogue |
| `Voice_BATTLE_D-TRICK_PHASE020_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-TRICK_PHASE020_000` | voice line | Scripts.json:CS_Battle_Trick_Wait_Select:Dialogue |
| `Voice_BATTLE_D-TRICK_PHASE020_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-TRICK_PHASE020_010` | voice line | Scripts.json:CS_Battle_Trick_Wait_Select:Dialogue |
| `Voice_BATTLE_D-TRICK_PHASE020_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-TRICK_PHASE020_020` | voice line | Scripts.json:CS_Battle_Trick_Wait_Select:Dialogue |
| `Voice_BATTLE_D-TRICK_PHASE020_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-TRICK_PHASE020_030` | voice line | Scripts.json:CS_Battle_Trick_Wait_Select:Dialogue |
| `Voice_BATTLE_D-TRICK_PHASE040_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-TRICK_PHASE040_000` | voice line | Scripts.json:CS_Battle_Trick_Wait_Select:Dialogue |
| `Voice_BATTLE_D-TRICK_PHASE040_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-TRICK_PHASE040_010` | voice line | Scripts.json:CS_Battle_Trick_Wait_Select:Dialogue |
| `Voice_BATTLE_D-TRICK_PHASE040_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-TRICK_PHASE040_020` | voice line | Scripts.json:CS_Battle_Trick_Wait_Select:Dialogue |
| `Voice_BATTLE_D-TRICK_PHASE040_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_D-TRICK_PHASE040_030` | voice line | Scripts.json:CS_Battle_Trick_Wait_Select:Dialogue |
| `Voice_BATTLE_DRAW_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_DRAW_000` | voice line | Scripts.json:CS_Battle_Draw:Dialogue |
| `Voice_BATTLE_DRAW_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_DRAW_010` | voice line | Scripts.json:CS_Battle_Draw:Dialogue |
| `Voice_BATTLE_DRAW_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_DRAW_020` | voice line | Scripts.json:CS_Battle_Draw:Dialogue |
| `Voice_BATTLE_DRAW_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_DRAW_030` | voice line | Scripts.json:CS_Battle_Draw:Dialogue |
| `Voice_BATTLE_DRAW_040.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_DRAW_040` | voice line | Scripts.json:CS_Battle_Draw:Dialogue |
| `Voice_BATTLE_F-TRICK_ARMAGEDDON_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_ARMAGEDDON_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_ARMAGEDDON_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_ARMAGEDDON_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_ASTARQUIL_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_ASTARQUIL_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_ASTARQUIL_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_ASTARQUIL_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_BLESS_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_BLESS_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_BLESS_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_BLESS_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_BLIND_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_BLIND_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_BLIND_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_BLIND_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_CHAOS_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_CHAOS_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_CHAOS_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_CHAOS_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_CHASER_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_CHASER_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_CHASER_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_CHASER_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_COMBO_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_COMBO_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_COMBO_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_COMBO_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_COMBO_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_COMBO_020` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_COMBO_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_COMBO_030` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_COMBO_040.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_COMBO_040` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_COMBO_050.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_COMBO_050` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_COMBO_060.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_COMBO_060` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_COMBO_070.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_COMBO_070` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_COMBO_080.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_COMBO_080` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_COMBO_090.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_COMBO_090` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_DECREE_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_DECREE_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_DECREE_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_DECREE_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_DOUBLE_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_DOUBLE_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_DOUBLE_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_DOUBLE_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_FIRST_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_FIRST_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_FOG_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_FOG_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_FOG_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_FOG_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_HANGOVER_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_HANGOVER_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_HANGOVER_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_HANGOVER_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_LAST_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_LAST_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_LAST_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_LAST_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_LIMIT_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_LIMIT_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_LIMIT_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_LIMIT_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_NG_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_NG_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_NG_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_NG_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_SEVEN_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_SEVEN_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_SEVEN_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_SEVEN_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_SPIRYTUS_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_SPIRYTUS_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_SPIRYTUS_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_SPIRYTUS_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_SUDDENDEATH_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_SUDDENDEATH_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_SUDDENDEATH_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_SUDDENDEATH_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_TAX_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_TAX_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_TAX_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_TAX_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_TRIPLE_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_TRIPLE_000` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_F-TRICK_TRIPLE_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_F-TRICK_TRIPLE_010` | voice line | Scripts.json:CS_Battle_FamRule_Suggest:Dialogue |
| `Voice_BATTLE_TRICK_BREAKTHROUGH_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_BREAKTHROUGH_000` | voice line | Scripts.json:CS_Trick_Breakthrough_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_BREAKTHROUGH_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_BREAKTHROUGH_010` | voice line | Scripts.json:CS_Trick_Breakthrough_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_BREAKTHROUGH_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_BREAKTHROUGH_020` | voice line | Scripts.json:CS_Trick_Breakthrough_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_BREAKTHROUGH_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_BREAKTHROUGH_030` | voice line | Scripts.json:CS_Trick_Breakthrough_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_CHECK_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_CHECK_000` | voice line | Scripts.json:CS_Trick_Check_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_CHECK_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_CHECK_010` | voice line | Scripts.json:CS_Trick_Check_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_CHECK_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_CHECK_020` | voice line | Scripts.json:CS_Trick_Check_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_CHECK_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_CHECK_030` | voice line | Scripts.json:CS_Trick_Check_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_COOLDOWN_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_COOLDOWN_000` | voice line | Scripts.json:CS_Trick_CoolDown_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_COOLDOWN_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_COOLDOWN_010` | voice line | Scripts.json:CS_Trick_CoolDown_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_COOLDOWN_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_COOLDOWN_020` | voice line | Scripts.json:CS_Trick_CoolDown_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_COOLDOWN_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_COOLDOWN_030` | voice line | Scripts.json:CS_Trick_CoolDown_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_DEMONBLESSING_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_DEMONBLESSING_000` | voice line | Scripts.json:CS_Trick_DemonBlessing_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_DEMONBLESSING_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_DEMONBLESSING_010` | voice line | Scripts.json:CS_Trick_DemonBlessing_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_DEMONBLESSING_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_DEMONBLESSING_020` | voice line | Scripts.json:CS_Trick_DemonBlessing_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_DEMONBLESSING_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_DEMONBLESSING_030` | voice line | Scripts.json:CS_Trick_DemonBlessing_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_DOPING_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_DOPING_000` | voice line | Scripts.json:CS_Trick_Doping_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_DOPING_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_DOPING_010` | voice line | Scripts.json:CS_Trick_Doping_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_DOPING_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_DOPING_020` | voice line | Scripts.json:CS_Trick_Doping_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_DOPING_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_DOPING_030` | voice line | Scripts.json:CS_Trick_Doping_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_HEAVENHELL_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_HEAVENHELL_000` | voice line | Scripts.json:CS_Trick_HeavenHell_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_HEAVENHELL_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_HEAVENHELL_010` | voice line | Scripts.json:CS_Trick_HeavenHell_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_HEAVENHELL_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_HEAVENHELL_020` | voice line | Scripts.json:CS_Trick_HeavenHell_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_HEAVENHELL_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_HEAVENHELL_030` | voice line | Scripts.json:CS_Trick_HeavenHell_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_MADNESSBELL_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_MADNESSBELL_000` | voice line | Scripts.json:CS_Trick_MadnessBell_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_MADNESSBELL_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_MADNESSBELL_010` | voice line | Scripts.json:CS_Trick_MadnessBell_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_MADNESSBELL_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_MADNESSBELL_020` | voice line | Scripts.json:CS_Trick_MadnessBell_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_MADNESSBELL_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_MADNESSBELL_030` | voice line | Scripts.json:CS_Trick_MadnessBell_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_PUKEYKISS_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_PUKEYKISS_000` | voice line | Scripts.json:CS_Trick_PukeyKiss:VoiceSyncDialogue |
| `Voice_BATTLE_TRICK_PUKEYKISS_001.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_PUKEYKISS_001` | voice line | Scripts.json:CS_Trick_PukeyKiss:VoiceSyncDialogue |
| `Voice_BATTLE_TRICK_PUKEYKISS_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_PUKEYKISS_010` | voice line | Scripts.json:CS_Trick_PukeyKiss:VoiceSyncDialogue |
| `Voice_BATTLE_TRICK_PUKEYKISS_011.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_PUKEYKISS_011` | voice line | Scripts.json:CS_Trick_PukeyKiss:VoiceSyncDialogue |
| `Voice_BATTLE_TRICK_PUKEYKISS_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_PUKEYKISS_020` | voice line | Scripts.json:CS_Trick_PukeyKiss:VoiceSyncDialogue |
| `Voice_BATTLE_TRICK_PUKEYKISS_021.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_PUKEYKISS_021` | voice line | Scripts.json:CS_Trick_PukeyKiss:VoiceSyncDialogue |
| `Voice_BATTLE_TRICK_PUKEYKISS_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_PUKEYKISS_030` | voice line | Scripts.json:CS_Trick_PukeyKiss:VoiceSyncDialogue |
| `Voice_BATTLE_TRICK_PUKEYKISS_031.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_PUKEYKISS_031` | voice line | Scripts.json:CS_Trick_PukeyKiss:VoiceSyncDialogue |
| `Voice_BATTLE_TRICK_RESETSHOT_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_RESETSHOT_000` | voice line | Scripts.json:CS_Trick_ResetShot_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_RESETSHOT_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_RESETSHOT_010` | voice line | Scripts.json:CS_Trick_ResetShot_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_RESETSHOT_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_RESETSHOT_020` | voice line | Scripts.json:CS_Trick_ResetShot_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_RESETSHOT_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_RESETSHOT_030` | voice line | Scripts.json:CS_Trick_ResetShot_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_TWOHAND_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_TWOHAND_000` | voice line | Scripts.json:CS_Trick_TwoHand_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_TWOHAND_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_TWOHAND_010` | voice line | Scripts.json:CS_Trick_TwoHand_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_TWOHAND_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_TWOHAND_020` | voice line | Scripts.json:CS_Trick_TwoHand_Reaction:Dialogue |
| `Voice_BATTLE_TRICK_TWOHAND_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_TRICK_TWOHAND_030` | voice line | Scripts.json:CS_Trick_TwoHand_Reaction:Dialogue |
| `Voice_BATTLE_WIN_PHASE000_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_WIN_PHASE000_000` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BATTLE_WIN_PHASE000_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_WIN_PHASE000_010` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BATTLE_WIN_PHASE000_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_WIN_PHASE000_020` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BATTLE_WIN_PHASE010_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_WIN_PHASE010_000` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BATTLE_WIN_PHASE010_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_WIN_PHASE010_010` | voice line | Scripts.json:CS_Battle_Win:VoiceSyncDialogue, Scripts.json:CS_EVENT_110_00:VoiceSyncDialogue |
| `Voice_BATTLE_WIN_PHASE010_020.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_WIN_PHASE010_020` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BATTLE_WIN_PHASE010_030.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_WIN_PHASE010_030` | voice line | Scripts.json:CS_Battle_Win:VoiceSyncDialogue, Scripts.json:CS_EVENT_110_00:VoiceSyncDialogue |
| `Voice_BATTLE_WIN_PHASE010_040.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_WIN_PHASE010_040` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BATTLE_WIN_PHASE040_000.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_WIN_PHASE040_000` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_BATTLE_WIN_PHASE040_010.wav` | `/Game/Bacchus/Audio/Voice/BATTLE_WIN_PHASE040_010` | voice line | Scripts.json:CS_Battle_Win:Dialogue |
| `Voice_EPILOGUE_000_000.wav` | `/Game/Bacchus/Audio/Voice/EPILOGUE_000_000` | voice line | Scripts.json:CS_EVENT_END10_00:Dialogue |
| `Voice_EPILOGUE_000_010.wav` | `/Game/Bacchus/Audio/Voice/EPILOGUE_000_010` | voice line | Scripts.json:CS_EVENT_END10_00:Dialogue |
| `Voice_EPILOGUE_000_020.wav` | `/Game/Bacchus/Audio/Voice/EPILOGUE_000_020` | voice line | Scripts.json:CS_EVENT_END10_00:Dialogue |
| `Voice_EPILOGUE_010_000.wav` | `/Game/Bacchus/Audio/Voice/EPILOGUE_010_000` | voice line | Scripts.json:CS_EVENT_CHALLENGE_100_00:Dialogue |
| `Voice_EPILOGUE_010_010.wav` | `/Game/Bacchus/Audio/Voice/EPILOGUE_010_010` | voice line | Scripts.json:CS_EVENT_CHALLENGE_100_00:Dialogue |
| `Voice_EVE_000_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_000_000` | voice line | Scripts.json:CS_EVENT_000_00:Dialogue |
| `Voice_EVE_000_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_000_010` | voice line | Scripts.json:CS_EVENT_000_00:Dialogue |
| `Voice_EVE_000_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_000_020` | voice line | Scripts.json:CS_EVENT_000_00:Dialogue |
| `Voice_EVE_000_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_000_030` | voice line | Scripts.json:CS_EVENT_000_01:Dialogue |
| `Voice_EVE_000_040.wav` | `/Game/Bacchus/Audio/Voice/EVE_000_040` | voice line | Scripts.json:CS_EVENT_000_01:Dialogue |
| `Voice_EVE_000_050.wav` | `/Game/Bacchus/Audio/Voice/EVE_000_050` | voice line | Scripts.json:CS_EVENT_000_01:Dialogue |
| `Voice_EVE_000_060.wav` | `/Game/Bacchus/Audio/Voice/EVE_000_060` | voice line | Scripts.json:CS_EVENT_000_01:Dialogue |
| `Voice_EVE_000_070.wav` | `/Game/Bacchus/Audio/Voice/EVE_000_070` | voice line | Scripts.json:CS_EVENT_000_01:Dialogue |
| `Voice_EVE_000_080.wav` | `/Game/Bacchus/Audio/Voice/EVE_000_080` | voice line | Scripts.json:CS_EVENT_000_01:Dialogue |
| `Voice_EVE_000_090.wav` | `/Game/Bacchus/Audio/Voice/EVE_000_090` | voice line | Scripts.json:CS_EVENT_000_01:Dialogue |
| `Voice_EVE_000_100.wav` | `/Game/Bacchus/Audio/Voice/EVE_000_100` | voice line | Scripts.json:CS_EVENT_000_01:Dialogue |
| `Voice_EVE_000_110.wav` | `/Game/Bacchus/Audio/Voice/EVE_000_110` | voice line | Scripts.json:CS_EVENT_000_01:Dialogue |
| `Voice_EVE_000_120.wav` | `/Game/Bacchus/Audio/Voice/EVE_000_120` | voice line | Scripts.json:CS_EVENT_000_01:Dialogue |
| `Voice_EVE_000_130.wav` | `/Game/Bacchus/Audio/Voice/EVE_000_130` | voice line | Scripts.json:CS_EVENT_000_01:Dialogue |
| `Voice_EVE_000_140.wav` | `/Game/Bacchus/Audio/Voice/EVE_000_140` | voice line | Scripts.json:CS_EVENT_000_01:Dialogue |
| `Voice_EVE_000_150.wav` | `/Game/Bacchus/Audio/Voice/EVE_000_150` | voice line | Scripts.json:CS_EVENT_000_01:Dialogue |
| `Voice_EVE_010_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_010_000` | voice line | Scripts.json:CS_EVENT_010_00:Dialogue |
| `Voice_EVE_010_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_010_010` | voice line | Scripts.json:CS_EVENT_010_00:Dialogue |
| `Voice_EVE_010_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_010_020` | voice line | Scripts.json:CS_EVENT_010_00:Dialogue |
| `Voice_EVE_010_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_010_030` | voice line | Scripts.json:CS_EVENT_010_00:Dialogue |
| `Voice_EVE_010_040.wav` | `/Game/Bacchus/Audio/Voice/EVE_010_040` | voice line | Scripts.json:CS_EVENT_010_00:Dialogue |
| `Voice_EVE_010_050.wav` | `/Game/Bacchus/Audio/Voice/EVE_010_050` | voice line | Scripts.json:CS_EVENT_010_00:Dialogue |
| `Voice_EVE_010_060.wav` | `/Game/Bacchus/Audio/Voice/EVE_010_060` | voice line | Scripts.json:CS_EVENT_010_00:Dialogue |
| `Voice_EVE_010_070.wav` | `/Game/Bacchus/Audio/Voice/EVE_010_070` | voice line | Scripts.json:CS_EVENT_010_00:Dialogue |
| `Voice_EVE_021_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_021_000` | voice line | Scripts.json:CS_Battle_Lose:Dialogue |
| `Voice_EVE_021_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_021_010` | voice line | Scripts.json:CS_Battle_Lose:Dialogue |
| `Voice_EVE_021_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_021_020` | voice line | Scripts.json:CS_Search_DoorToBar:Dialogue |
| `Voice_EVE_021_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_021_030` | voice line | Scripts.json:CS_Search_DoorToBar:Dialogue |
| `Voice_EVE_021_040.wav` | `/Game/Bacchus/Audio/Voice/EVE_021_040` | voice line | Scripts.json:CS_Search_DoorToBar:Dialogue |
| `Voice_EVE_022_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_022_000` | voice line | Scripts.json:CS_Battle_Lose:Dialogue |
| `Voice_EVE_022_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_022_010` | voice line | Scripts.json:CS_Battle_Lose:Dialogue |
| `Voice_EVE_022_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_022_020` | voice line | Scripts.json:CS_Search_DoorToBar:Dialogue |
| `Voice_EVE_022_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_022_030` | voice line | Scripts.json:CS_Search_DoorToBar:Dialogue |
| `Voice_EVE_023_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_023_000` | voice line | Scripts.json:CS_Battle_Lose:Dialogue |
| `Voice_EVE_023_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_023_010` | voice line | Scripts.json:CS_Battle_Lose:Dialogue |
| `Voice_EVE_023_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_023_020` | voice line | Scripts.json:CS_Battle_Lose:Dialogue |
| `Voice_EVE_023_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_023_030` | voice line | Scripts.json:CS_Search_DoorToBar:Dialogue |
| `Voice_EVE_023_040.wav` | `/Game/Bacchus/Audio/Voice/EVE_023_040` | voice line | Scripts.json:CS_Search_DoorToBar:Dialogue |
| `Voice_EVE_023_050.wav` | `/Game/Bacchus/Audio/Voice/EVE_023_050` | voice line | Scripts.json:CS_Search_DoorToBar:Dialogue |
| `Voice_EVE_030_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_030_000` | voice line | Scripts.json:CS_EVENT_030_00:Dialogue |
| `Voice_EVE_030_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_030_010` | voice line | Scripts.json:CS_EVENT_030_00:Dialogue |
| `Voice_EVE_030_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_030_020` | voice line | Scripts.json:CS_EVENT_030_00:Dialogue |
| `Voice_EVE_030_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_030_030` | voice line | Scripts.json:CS_EVENT_030_00:Dialogue |
| `Voice_EVE_030_040.wav` | `/Game/Bacchus/Audio/Voice/EVE_030_040` | voice line | Scripts.json:CS_EVENT_030_00:Dialogue |
| `Voice_EVE_030_050.wav` | `/Game/Bacchus/Audio/Voice/EVE_030_050` | voice line | Scripts.json:CS_EVENT_030_00:Dialogue |
| `Voice_EVE_030_060.wav` | `/Game/Bacchus/Audio/Voice/EVE_030_060` | voice line | Scripts.json:CS_EVENT_030_00:Dialogue |
| `Voice_EVE_040_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_040_000` | voice line | Scripts.json:CS_EVENT_040_00:Dialogue |
| `Voice_EVE_040_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_040_010` | voice line | Scripts.json:CS_EVENT_040_00:Dialogue, Scripts.json:CS_EVENT_070_00:Dialogue |
| `Voice_EVE_040_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_040_020` | voice line | Scripts.json:CS_EVENT_040_01:Dialogue |
| `Voice_EVE_040_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_040_030` | voice line | Scripts.json:CS_EVENT_040_01:Dialogue |
| `Voice_EVE_050_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_050_000` | voice line | Scripts.json:CS_EVENT_050_00:Dialogue |
| `Voice_EVE_050_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_050_010` | voice line | Scripts.json:CS_EVENT_050_00:Dialogue |
| `Voice_EVE_050_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_050_020` | voice line | Scripts.json:CS_EVENT_050_00:Dialogue |
| `Voice_EVE_050_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_050_030` | voice line | Scripts.json:CS_EVENT_050_00:Dialogue |
| `Voice_EVE_060_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_060_000` | voice line | Scripts.json:CS_EVENT_070_00:Dialogue |
| `Voice_EVE_060_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_060_010` | voice line | Scripts.json:CS_EVENT_060_01:Dialogue |
| `Voice_EVE_060_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_060_020` | voice line | Scripts.json:CS_EVENT_060_01:Dialogue |
| `Voice_EVE_060_050.wav` | `/Game/Bacchus/Audio/Voice/EVE_060_050` | voice line | Scripts.json:CS_EVENT_060_01:Dialogue |
| `Voice_EVE_070_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_070_000` | voice line | Scripts.json:CS_EVENT_070_00:Dialogue |
| `Voice_EVE_070_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_070_010` | voice line | Scripts.json:CS_EVENT_070_01:Dialogue |
| `Voice_EVE_080_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_080_000` | voice line | Scripts.json:CS_EVENT_080_00:Dialogue, Scripts.json:CS_EVENT_110_01:Dialogue |
| `Voice_EVE_090_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_090_000` | voice line | Scripts.json:CS_EVENT_090_00:Dialogue |
| `Voice_EVE_090_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_090_010` | voice line | Scripts.json:CS_EVENT_090_00:Dialogue |
| `Voice_EVE_090_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_090_020` | voice line | Scripts.json:CS_EVENT_090_00:Dialogue |
| `Voice_EVE_090_035.wav` | `/Game/Bacchus/Audio/Voice/EVE_090_035` | voice line | Scripts.json:CS_EVENT_090_00:Dialogue |
| `Voice_EVE_090_040.wav` | `/Game/Bacchus/Audio/Voice/EVE_090_040` | voice line | Scripts.json:CS_EVENT_090_01:Dialogue |
| `Voice_EVE_090_050.wav` | `/Game/Bacchus/Audio/Voice/EVE_090_050` | voice line | Scripts.json:CS_EVENT_090_01:Dialogue |
| `Voice_EVE_090_060.wav` | `/Game/Bacchus/Audio/Voice/EVE_090_060` | voice line | Scripts.json:CS_EVENT_090_01:Dialogue |
| `Voice_EVE_100_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_100_000` | voice line | Scripts.json:CS_EVENT_100_00:Dialogue |
| `Voice_EVE_100_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_100_010` | voice line | Scripts.json:CS_EVENT_100_00:Dialogue |
| `Voice_EVE_100_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_100_020` | voice line | Scripts.json:CS_EVENT_100_00:Dialogue |
| `Voice_EVE_100_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_100_030` | voice line | Scripts.json:CS_EVENT_100_00:Dialogue |
| `Voice_EVE_110_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_110_000` | voice line | Scripts.json:CS_EVENT_110_00:Dialogue |
| `Voice_EVE_110_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_110_010` | voice line | Scripts.json:CS_EVENT_110_00:Dialogue, Scripts.json:CS_EVENT_GoddessFragment_00:Dialogue |
| `Voice_EVE_110_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_110_020` | voice line | Scripts.json:CS_EVENT_110_01:Dialogue |
| `Voice_EVE_110_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_110_030` | voice line | Scripts.json:CS_EVENT_110_01:Dialogue |
| `Voice_EVE_110_040.wav` | `/Game/Bacchus/Audio/Voice/EVE_110_040` | voice line | Scripts.json:CS_EVENT_110_01:Dialogue |
| `Voice_EVE_120_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_120_000` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue |
| `Voice_EVE_120_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_120_010` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue |
| `Voice_EVE_120_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_120_020` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue |
| `Voice_EVE_120_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_120_030` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue |
| `Voice_EVE_120_040.wav` | `/Game/Bacchus/Audio/Voice/EVE_120_040` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue |
| `Voice_EVE_120_050.wav` | `/Game/Bacchus/Audio/Voice/EVE_120_050` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue |
| `Voice_EVE_120_060.wav` | `/Game/Bacchus/Audio/Voice/EVE_120_060` | voice line | Scripts.json:CS_EVENT_120_00:Dialogue |
| `Voice_EVE_200_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_200_000` | voice line | Scripts.json:CS_EVENT_200_00:Dialogue |
| `Voice_EVE_200_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_200_010` | voice line | Scripts.json:CS_EVENT_200_00:Dialogue |
| `Voice_EVE_200_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_200_020` | voice line | Scripts.json:CS_EVENT_200_00:Dialogue |
| `Voice_EVE_200_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_200_030` | voice line | Scripts.json:CS_EVENT_200_00:Dialogue |
| `Voice_EVE_200_040.wav` | `/Game/Bacchus/Audio/Voice/EVE_200_040` | voice line | Scripts.json:CS_EVENT_200_00:Dialogue |
| `Voice_EVE_200_050.wav` | `/Game/Bacchus/Audio/Voice/EVE_200_050` | voice line | Scripts.json:CS_EVENT_200_00:Dialogue |
| `Voice_EVE_200_060.wav` | `/Game/Bacchus/Audio/Voice/EVE_200_060` | voice line | Scripts.json:CS_EVENT_200_00:Dialogue |
| `Voice_EVE_200_080.wav` | `/Game/Bacchus/Audio/Voice/EVE_200_080` | voice line | Scripts.json:CS_EVENT_200_00:Dialogue |
| `Voice_EVE_200_090.wav` | `/Game/Bacchus/Audio/Voice/EVE_200_090` | voice line | Scripts.json:CS_EVENT_200_00:Dialogue |
| `Voice_EVE_200_100.wav` | `/Game/Bacchus/Audio/Voice/EVE_200_100` | voice line | Scripts.json:CS_EVENT_200_00:Dialogue |
| `Voice_EVE_220_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_220_000` | voice line | Scripts.json:CS_EVENT_220_00:Dialogue |
| `Voice_EVE_220_000_00.wav` | `/Game/Bacchus/Audio/Voice/EVE_220_000_00` | voice line | Scripts.json:CS_EVENT_220_00:Dialogue |
| `Voice_EVE_220_000_01.wav` | `/Game/Bacchus/Audio/Voice/EVE_220_000_01` | voice line | Scripts.json:CS_EVENT_220_00:Dialogue |
| `Voice_EVE_220_000_02.wav` | `/Game/Bacchus/Audio/Voice/EVE_220_000_02` | voice line | Scripts.json:CS_EVENT_220_00:Dialogue |
| `Voice_EVE_220_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_220_010` | voice line | Scripts.json:CS_EVENT_220_00:Dialogue |
| `Voice_EVE_220_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_220_020` | voice line | Scripts.json:CS_EVENT_220_00:Dialogue |
| `Voice_EVE_220_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_220_030` | voice line | Scripts.json:CS_EVENT_220_00:Dialogue |
| `Voice_EVE_220_040.wav` | `/Game/Bacchus/Audio/Voice/EVE_220_040` | voice line | Scripts.json:CS_EVENT_220_00:Dialogue |
| `Voice_EVE_220_050.wav` | `/Game/Bacchus/Audio/Voice/EVE_220_050` | voice line | Scripts.json:CS_EVENT_220_00:Dialogue |
| `Voice_EVE_220_060.wav` | `/Game/Bacchus/Audio/Voice/EVE_220_060` | voice line | Scripts.json:CS_EVENT_220_00:Dialogue |
| `Voice_EVE_220_070.wav` | `/Game/Bacchus/Audio/Voice/EVE_220_070` | voice line | Scripts.json:CS_EVENT_220_01:Dialogue |
| `Voice_EVE_220_080.wav` | `/Game/Bacchus/Audio/Voice/EVE_220_080` | voice line | Scripts.json:CS_EVENT_220_01:Dialogue |
| `Voice_EVE_230_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_230_000` | voice line | Scripts.json:CS_EVENT_230_00:Dialogue, Scripts.json:CS_EVENT_CHALLENGE_100_00:Dialogue |
| `Voice_EVE_230_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_230_030` | voice line | Scripts.json:CS_EVENT_230_00:Dialogue |
| `Voice_EVE_230_040.wav` | `/Game/Bacchus/Audio/Voice/EVE_230_040` | voice line | Scripts.json:CS_EVENT_230_00:Dialogue |
| `Voice_EVE_230_050.wav` | `/Game/Bacchus/Audio/Voice/EVE_230_050` | voice line | Scripts.json:CS_EVENT_230_00:Dialogue |
| `Voice_EVE_240_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_240_000` | voice line | Scripts.json:CS_EVENT_230_00:Dialogue |
| `Voice_EVE_240_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_240_010` | voice line | Scripts.json:CS_EVENT_230_00:Dialogue |
| `Voice_EVE_240_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_240_020` | voice line | Scripts.json:CS_EVENT_230_00:Dialogue |
| `Voice_EVE_240_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_240_030` | voice line | Scripts.json:CS_EVENT_230_00:Dialogue |
| `Voice_EVE_240_040.wav` | `/Game/Bacchus/Audio/Voice/EVE_240_040` | voice line | Scripts.json:CS_EVENT_230_00:Dialogue |
| `Voice_EVE_240_050.wav` | `/Game/Bacchus/Audio/Voice/EVE_240_050` | voice line | Scripts.json:CS_EVENT_230_00:Dialogue |
| `Voice_EVE_240_060.wav` | `/Game/Bacchus/Audio/Voice/EVE_240_060` | voice line | Scripts.json:CS_EVENT_230_00:Dialogue |
| `Voice_EVE_240_070.wav` | `/Game/Bacchus/Audio/Voice/EVE_240_070` | voice line | Scripts.json:CS_EVENT_230_00:Dialogue |
| `Voice_EVE_240_080.wav` | `/Game/Bacchus/Audio/Voice/EVE_240_080` | voice line | Scripts.json:CS_EVENT_230_00:Dialogue |
| `Voice_EVE_CHALLENGE_000_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_CHALLENGE_000_000` | voice line | Scripts.json:CS_EVENT_CHALLENGE_000_00:Dialogue |
| `Voice_EVE_CHALLENGE_000_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_CHALLENGE_000_010` | voice line | Scripts.json:CS_EVENT_CHALLENGE_000_00:Dialogue |
| `Voice_EVE_CHALLENGE_100_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_CHALLENGE_100_000` | voice line | Scripts.json:CS_EVENT_CHALLENGE_100_00:Dialogue |
| `Voice_EVE_CHALLENGE_100_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_CHALLENGE_100_010` | voice line | Scripts.json:CS_EVENT_CHALLENGE_100_00:Dialogue |
| `Voice_EVE_CHALLENGE_100_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_CHALLENGE_100_020` | voice line | Scripts.json:CS_EVENT_CHALLENGE_100_00:Dialogue |
| `Voice_EVE_END01_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_END01_000` | voice line | Scripts.json:CS_EVENT_020_00:Dialogue |
| `Voice_EVE_END01_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_END01_010` | voice line | Scripts.json:CS_EVENT_020_00:Dialogue |
| `Voice_EVE_END01_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_END01_020` | voice line | Scripts.json:CS_EVENT_020_00:Dialogue |
| `Voice_EVE_END01_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_END01_030` | voice line | Scripts.json:CS_EVENT_020_00:Dialogue |
| `Voice_EVE_END01_040.wav` | `/Game/Bacchus/Audio/Voice/EVE_END01_040` | voice line | Scripts.json:CS_EVENT_020_00:Dialogue |
| `Voice_EVE_END01_050.wav` | `/Game/Bacchus/Audio/Voice/EVE_END01_050` | voice line | Scripts.json:CS_EVENT_020_00:Dialogue |
| `Voice_EVE_END01_060.wav` | `/Game/Bacchus/Audio/Voice/EVE_END01_060` | voice line | Scripts.json:CS_EVENT_020_00:Dialogue |
| `Voice_EVE_END02_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_END02_000` | voice line | Scripts.json:CS_EVENT_END02_00:Dialogue |
| `Voice_EVE_END02_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_END02_010` | voice line | Scripts.json:CS_EVENT_END02_00:Dialogue |
| `Voice_EVE_END02_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_END02_020` | voice line | Scripts.json:CS_EVENT_END02_00:Dialogue |
| `Voice_EVE_END02_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_END02_030` | voice line | Scripts.json:CS_EVENT_END02_00:Dialogue |
| `Voice_EVE_END02_040.wav` | `/Game/Bacchus/Audio/Voice/EVE_END02_040` | voice line | Scripts.json:CS_EVENT_END02_00:Dialogue |
| `Voice_EVE_END02_045.wav` | `/Game/Bacchus/Audio/Voice/EVE_END02_045` | voice line | Scripts.json:CS_EVENT_END02_00:Dialogue |
| `Voice_EVE_END02_050.wav` | `/Game/Bacchus/Audio/Voice/EVE_END02_050` | voice line | Scripts.json:CS_EVENT_END02_00:Dialogue |
| `Voice_EVE_END02_060.wav` | `/Game/Bacchus/Audio/Voice/EVE_END02_060` | voice line | Scripts.json:CS_EVENT_END02_00:Dialogue |
| `Voice_EVE_END02_070.wav` | `/Game/Bacchus/Audio/Voice/EVE_END02_070` | voice line | Scripts.json:CS_EVENT_END02_00:Dialogue |
| `Voice_EVE_END03_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_END03_000` | voice line | Scripts.json:CS_EVENT_END03_00:Dialogue |
| `Voice_EVE_END03_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_END03_010` | voice line | Scripts.json:CS_EVENT_END03_00:Dialogue |
| `Voice_EVE_END03_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_END03_020` | voice line | Scripts.json:CS_EVENT_END03_00:Dialogue |
| `Voice_EVE_END03_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_END03_030` | voice line | Scripts.json:CS_EVENT_END03_00:Dialogue |
| `Voice_EVE_END03_040.wav` | `/Game/Bacchus/Audio/Voice/EVE_END03_040` | voice line | Scripts.json:CS_EVENT_END03_00:Dialogue |
| `Voice_EVE_END03_050.wav` | `/Game/Bacchus/Audio/Voice/EVE_END03_050` | voice line | Scripts.json:CS_EVENT_END03_00:Dialogue |
| `Voice_EVE_END03_060.wav` | `/Game/Bacchus/Audio/Voice/EVE_END03_060` | voice line | Scripts.json:CS_EVENT_END03_00:Dialogue |
| `Voice_EVE_END04_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_END04_010` | voice line | Scripts.json:CS_EVENT_END03_00:Dialogue |
| `Voice_EVE_END04_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_END04_020` | voice line | Scripts.json:CS_EVENT_END03_00:Dialogue |
| `Voice_EVE_END05_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_END05_000` | voice line | Scripts.json:CS_EVENT_END05_00:Dialogue |
| `Voice_EVE_END05_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_END05_010` | voice line | Scripts.json:CS_EVENT_END05_00:Dialogue |
| `Voice_EVE_END06_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_END06_000` | voice line | Scripts.json:CS_EVENT_END06_00:Dialogue |
| `Voice_EVE_END06_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_END06_010` | voice line | Scripts.json:CS_EVENT_END06_00:Dialogue |
| `Voice_EVE_END07_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_END07_000` | voice line | Scripts.json:CS_EVENT_END07_01:Dialogue |
| `Voice_EVE_END07_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_END07_010` | voice line | Scripts.json:CS_EVENT_END07_01:Dialogue |
| `Voice_EVE_END07_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_END07_020` | voice line | Scripts.json:CS_EVENT_END07_01:Dialogue |
| `Voice_EVE_END08_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_END08_000` | voice line | Scripts.json:CS_EVENT_END08_00:Dialogue |
| `Voice_EVE_END08_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_END08_010` | voice line | Scripts.json:CS_EVENT_END08_00:Dialogue |
| `Voice_EVE_END08_020.wav` | `/Game/Bacchus/Audio/Voice/EVE_END08_020` | voice line | Scripts.json:CS_EVENT_END08_00:Dialogue |
| `Voice_EVE_END08_030.wav` | `/Game/Bacchus/Audio/Voice/EVE_END08_030` | voice line | Scripts.json:CS_EVENT_END08_00:Dialogue |
| `Voice_EVE_END08_040.wav` | `/Game/Bacchus/Audio/Voice/EVE_END08_040` | voice line | Scripts.json:CS_EVENT_END08_00:Dialogue |
| `Voice_EVE_END08_050.wav` | `/Game/Bacchus/Audio/Voice/EVE_END08_050` | voice line | Scripts.json:CS_EVENT_END08_00:Dialogue |
| `Voice_EVE_END09_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_END09_000` | voice line | Scripts.json:CS_EVENT_END09_00:Dialogue |
| `Voice_EVE_END09_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_END09_010` | voice line | Scripts.json:CS_EVENT_END09_00:Dialogue |
| `Voice_EVE_END10_000.wav` | `/Game/Bacchus/Audio/Voice/EVE_END10_000` | voice line | Scripts.json:CS_EVENT_END10_00:Dialogue |
| `Voice_EVE_END10_010.wav` | `/Game/Bacchus/Audio/Voice/EVE_END10_010` | voice line | Scripts.json:CS_EVENT_END10_00:Dialogue |
| `Voice_SYS_CONTINUE_000.wav` | `/Game/Bacchus/Audio/Voice/SYS_CONTINUE_000` | voice line | Scripts.json:CS_Title_Continue:Dialogue |
| `Voice_SYS_CONTINUE_010.wav` | `/Game/Bacchus/Audio/Voice/SYS_CONTINUE_010` | voice line | Scripts.json:CS_Title_Continue:Dialogue |
| `Voice_SYS_CONTINUE_020.wav` | `/Game/Bacchus/Audio/Voice/SYS_CONTINUE_020` | voice line | Scripts.json:CS_Title_Continue:Dialogue |
| `Voice_SYS_EXIT_000.wav` | `/Game/Bacchus/Audio/Voice/SYS_EXIT_000` | voice line | Scripts.json:CS_Menu_Exit:Dialogue, Scripts.json:CS_Title_Exit:Dialogue |
| `Voice_SYS_EXIT_010.wav` | `/Game/Bacchus/Audio/Voice/SYS_EXIT_010` | voice line | Scripts.json:CS_Menu_Exit:Dialogue, Scripts.json:CS_Title_Exit:Dialogue |
| `Voice_SYS_EXIT_020.wav` | `/Game/Bacchus/Audio/Voice/SYS_EXIT_020` | voice line | Scripts.json:CS_Menu_Exit:Dialogue, Scripts.json:CS_Title_Exit:Dialogue |
| `Voice_SYS_NEWGAME_000.wav` | `/Game/Bacchus/Audio/Voice/SYS_NEWGAME_000` | voice line | Scripts.json:CS_Title_NewGame:Dialogue |
| `Voice_SYS_POSE_000.wav` | `/Game/Bacchus/Audio/Voice/SYS_POSE_000` | voice line | Scripts.json:CS_Battle_Pose:Dialogue |
| `Voice_SYS_POSE_010.wav` | `/Game/Bacchus/Audio/Voice/SYS_POSE_010` | voice line | Scripts.json:CS_Battle_Pose:Dialogue |
| `Voice_SYS_POSE_020.wav` | `/Game/Bacchus/Audio/Voice/SYS_POSE_020` | voice line | Scripts.json:CS_Battle_Pose:Dialogue |
| `Voice_SYS_POSE_030.wav` | `/Game/Bacchus/Audio/Voice/SYS_POSE_030` | voice line | Scripts.json:CS_Battle_Pose:Dialogue |
| `Voice_SYS_POSE_040.wav` | `/Game/Bacchus/Audio/Voice/SYS_POSE_040` | voice line | Scripts.json:CS_Battle_Pose:Dialogue |
| `Voice_SYS_SETTINGS_000.wav` | `/Game/Bacchus/Audio/Voice/SYS_SETTINGS_000` | voice line | Scripts.json:CS_Title_Settings:Dialogue |
| `Voice_SYS_SETTINGS_010.wav` | `/Game/Bacchus/Audio/Voice/SYS_SETTINGS_010` | voice line | Scripts.json:CS_Title_Settings:Dialogue |
| `Voice_SYS_SETTINGS_020.wav` | `/Game/Bacchus/Audio/Voice/SYS_SETTINGS_020` | voice line | Scripts.json:CS_Title_Settings:Dialogue |
| `Voice_SYS_SETTINGS_030.wav` | `/Game/Bacchus/Audio/Voice/SYS_SETTINGS_030` | voice line | Scripts.json:CS_Title_Settings:Dialogue |

