# Original game reference (use this to check every conversion)

The workspace is staged with the original game's extracted **1.0.2 / v1.2** data and the
evidence captured from the original Unreal Engine game. Compare the Swift port and your
UE rewrite against these originals, not against another port.

## Original data in `C:\agent-kit\` (Windows RDP)

- `Resources/data/` — original game data tables (266 JSON files: 261 under `Game/` + 5 top-level `AuraPoints.json`, `FamAnim.json`, `FamMouth.json`, `Scripts.json`, `Seq.json`):
  - `Scripts.json` (original script bytecode/opcode programs), `Seq.json`,
    `AuraPoints.json`, `FamAnim.json`, `FamMouth.json`.
  - `Game/EventScript/Event/*` (CS_EVENT_* scripts), `Game/EventScript/StaffRoll/*`.
  - `Game/Gameplay/MainGame/**` — `DA_MainGameRule.json` + `DT_PlayerLevelStatus.json`
    at the top, then `Deck/`, `Drink/`, `InteractPoint/`, `KeyItem/`, `Level/`, `Other/`,
    `SkillItem/` (incl. `FamSkill/`), `Soul/`, `Tips/` (cards, drinks, fam skills, rules,
    levels, decks, souls, items).
  - `Game/Gameplay/Input`, `Prop`, `Search`, `Character` (search layout/items,
    props, input defaults, character data).
- `Resources/text/` — all 17 original text tables (`UI`, `System`, `Battle`,
  `BarTalk`, `Bar_Femme`, `Trick`, `SoulsSkill`, `Help`, `Item`, `Drink`, `FamRule`,
  `EndingCall`, `Event`, `DEMO`, ...). Text lookups must use the exact table/key strings.
- `Resources/wb/` — all 99 original WB widget layout JSONs (WB_Setting, WB_MainGame*,
  WB_Choise, WB_GameMenu, WB_Title, ...). All coordinates/sizes/pivots/widget names come
  from here.
- `reference/bar-json/` — decoded original UE bar scene dumps: `bar_layout.json`
  (310 actors, lights, cameras, materials), `bar_assets.json`, `bar_meta.json`,
  `bar_orig_mats.json`, `bar_walk.json` (walkability grid).
- `context/v12-delta-evidence.md` — verified original 1.0.2 pack equality: Text 17/17,
  UI 99/99, 261/261 Game JSONs sha256 identical to `pack_data`; 1.0.1/1.0.2 delta list
  (settings rows, HardModifiers Astaquila, zh-Hant lines).
- `context/v12-inventory.md` — original UE class/widget/rule map (`DGRules.h/cpp`,
  `DGMatch.cpp/.h`, `DGMatchUI.cpp`, `DGMenus.cpp`, `DGUI.cpp`, `EDGSet` defaults/order,
  settings effects, WB widgets).
- `context/v12-settings-ui-notes.md` — original settings rows/options/labels.
- `context/evidence-ledger.md` — verified original UE rendering/camera/lighting facts
  (bar scene actors, lights, FOV/camera rigs, DOF, bottle cards, chroma-key Fam, walk
  exposure/lighting).
- `context/status.md`, `context/u15_audit.md`, `context/v12-unit-plan.md` — verified
  behavior/acceptance history and known deviations/gaps.

The full original game package (`/var/jb/var/mobile/original/` on phone, `pack_data`
including Fonts/UI/images and `bar/`, `img/`, `fonts/`, `frames/` binaries) is NOT
downloadable on Windows RDP; only `Resources/data|text|wb` and `reference/bar-json` are
staged. If a check needs those binaries or a running original game, mark it
`PENDING MAC` / `PENDING ASSET` and record exactly what is needed.

## Rules for comparison

1. For every function/type converted, look up the corresponding original data value(s)
   (JSON key/value, table key, WB node rect, formula coefficients) and record the
   evidence in your report table. Counts must match (e.g. 99 WB screens, 262 data JSONs).
2. If the Swift port differs from original data/evidence, follow the original game and
   document the Swift discrepancy + the UE fix (`file:line`).
3. Do not invent missing data, assets, screens, sounds or behavior. Mark missing items
   `PENDING ASSET` / `UNKNOWN`.
4. **Do not open or copy `reference/reflux-player/**`.** It is a third-party port and is
   excluded per the project rule (`no reflux-player`). Use only the original data above,
   the context docs, and the native Swift sources (`Sources/`).
