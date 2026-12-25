# Status log & next steps

## 2026-12-18 12:25 UTC
- Commit `5f52b6d` on `main`.
- CI run `50272934885` (mode=compile, macos-26-intel): **success**, 25m19s (10:08→10:33 UTC), commit `5f52b6d`. Steps all green: cache restore, license activation, export artifact download, prepare project, Unity import + script compile, ContentProbe, artifact uploads, license return.
- Previous runs: `50271249826` failure (8m, compile error), `50270034089` failure (6m55s), `50221238948` failure (8m29s), `50217788591` failure (20m38s, first import); export `50213768991` success (4m55s); decompile `50212471357` success (2m40s).
- Progress automation `aut_2893a87aa001WXqcoViRaf1Hfh` (recreated 2026-12-18 12:57 UTC after old paused automation `aut_28717af7f001jD1XOkwb5rcFyU` failed when its authorizing session disappeared) writes every 3 min from `/var/jb/tmp/av43/progress-pct` (currently `58`) and `progress-note` (`Reconstructing Localization assets, UPM packages and Addressables content for native build`) to `/var/jb/var/mobile/mdrg-progress.txt` + `mdrg-progress-history.txt`.
- Local state: `av43/loc-dump.json` decoded 420 tables + 30 Locale + 14 SharedTableData from the 64 non-audio bundles; probe output in `av43/probe-art/`; UPM tgz + pkgs staged in `av43/`; `av43/native-repo` clean except untracked `scripts/music-map.json`.
- Device: iPhone 12,8 (iOS 16.5, arm64), TrollStore; wrapper fallback release `ios-build-2` installed.

## Next steps
1. Reconstruct Localization assets (`StringTable`/`AssetTable`/`SharedTableData`/`Locale`/`LocalizationSettings`) from `loc-dump.json` + `catalog-assets.json`; preserve GUIDs (Blog `0e85b08855f694a79b8055fab48ff580`, Comments `2f418bb0af6674f619d489fe8ff6c2e7`, etc.).
2. Handle audio for iOS: 87 `AudioClip` bundles are StandaloneOSX; either rebuild/re-import for iOS (Addressables content build) or patch the 4 Addressables call sites (`SoundSingleton`, `MusicWithInfo`, `AudioClipWrapperAddressables`, `ModdableTable`) / wire exported ogg/wav resources (253 files, 465.9 MB; `music-map.json`).
3. Add the generated content/scripts into `prepare_project.py` or a build step in `ios.yml`; update `ContentProbe` to validate reconstructed assets if helpful.
4. Run `ios.yml` `mode=compile` to verify; then `mode=build` to produce unsigned IPA, release `ios-build-N`, install via TrollStore and debug runtime on device.
5. Update `av43/progress-pct` / `progress-note` at milestones.

## Useful commands
- View run: `gh run view <id> --repo aminegold1970-bot/MyDystopianRobotGirlfriend-Unity-iOS --json status,conclusion,jobs`
- Download artifacts: `gh run download <id> --repo ... -n content-probe-1` / `unity-diagnostics-logs-1`
- Logs local: `/var/jb/tmp/av43/logs-50272934885/_temp/unity-import.log`, `unity-probe.log`.

## 2026-12-18 14:30 UTC
- Set up cross-session continuity: `memory/ACTIVE_TASK.md` (read-first summary), `session-continuity` skill, global AGENTS.md rule, `files/scripts/set-progress.sh` helper. Future sessions must read ACTIVE_TASK.md + project memory and update at every milestone.
- Active build run: `50312120502` (mode=build, macos-26-intel, started 14:09 UTC, commit `5f52b6d`), in progress at step 13/27 (Unity import + compile). Progress 62%.

## 2026-12-18 ~16:00 UTC
- Build run `50312120502` (mode=build, commit `5f52b6d`): **success** (14:09→14:59 UTC, 49m41s).
- Published prerelease **`ios-build-6`** — "My Dystopian Robot Girlfriend iOS v0.97.12 (build 1) - unsigned"; asset `MDRG-unsigned.ipa` (564,856,924 bytes).
  - URL: https://github.com/aminegold1970-bot/MyDystopianRobotGirlfriend-Unity-iOS/releases/download/ios-build-6/MDRG-unsigned.ipa
- Progress set to 100 (`av43/progress-pct`). Next: user installs via TrollStore, collect device bugs/screenshots, iterate.

## 2026-12-20 18:15 UTC — v0.98.2 update
- User asked to update port to 0.98.2 from pixeldrain list `https://pixeldrain.com/l/ScFT3smR`. Chosen `MDRG0.98.2 - Mac.zip` (id `wpdBkezM`, 586,642,293 B, sha256 `b98c4d0cec67b5aeb4a903514879e90dd12b67853f3f2198935612dc377a3050`); original Info.plist 0.98.2, Unity `6000.3.30f1` (changeset `2fdaaa454674`), GameAssembly.dll 4,373,504 B (0.97.12 4,047,360 B).
- Commits on `main`: `0caed5f` (pixeldrain fetch script + Unity 6000.3.30f1 + defaults 0.98.2), `a4223bb` (export_run_id default 50658860288), `fa9701c` (prepare_project.py patch for 0.98.2 Item.cs `[NotNull]` ambiguity), `35d4c55` (README).
- Export run `50658860288` success: 9647 files / 1,342,657,035 B, ProjectVersion 6000.3.30f1, asset count 44,749; same benign PhysicsManager 4-byte warning + expected SerializeReference warnings as 0.97.12.
- First compile run `50659659482` (head `a4223bb`) failed at step 14 with only `Item.cs(2380,3): error CS0104: 'NotNull' ambiguous between JetBrains.Annotations.NotNullAttribute and System.Diagnostics.CodeAnalysis.NotNullAttribute`. Prepare log confirmed `_R`→`_R` 1946 files, 5 zero-size WAV headers repaired, 87 songs wired, 87 music clips wired, 53 plugin metas, all prior patches applied. Localization extraction: 30 locales, 14 shared tables, 360 table files, 965,545 entries (101,871 SmartFormat), 60 empty skipped, 0 orphans, 88.8MB resources (vs 0.97.12: 949,861 entries).
- Fix `fa9701c` adds generic alias pass `using NotNull = JetBrains.Annotations.NotNullAttribute;` in files importing both namespaces and using unqualified `NotNull`. New build run `50661405791` dispatched 18:11:25 UTC (head `fa9701c`, mode=build). Validate with updated `/var/jb/tmp/opencode/validate_mdrg.py` expecting 0.98.2.

## 2026-12-20 18:45 UTC — 0.98.2 compile fix #2 + text/font/color verification
- Compile run `50661405791` (head `fa9701c`) failed only on 0.98.2 decompile artifact `ModCreatorPopup.cs(1270,97) CS0136` + `(1272,12) CS0019`: inner foreach var `group` (KeyValuePair) shadowed lambda param `group` (ColoringGroupEnum) and `if (group.Key == group)` compared enum to KVP. Compile-only run `50662205480` (head `a72e6dc`) printed source context 1258-1275 confirming exact lines; job log saved `/var/jb/tmp/opencode/job_50662205480.log`.
- Commit `d327ed4`: `prepare_project.py` patch #8 renames inner foreach var to `groupPair` (`groupPair.Key`, `groupPair.Value.Parts`) in ModCreatorPopup ColoringGroup lambda; new `scripts/verify_localization_assets.py` + workflow step "Verify localization text, font and colour assets" (runs on 0.98.2 export zip + prepared project, logs to `verify-localization-assets.log` in diagnostics artifact); `MdrgLocalizationBootstrap` runtime self-test now logs selected locale's 5 `LocaleFontMetadata.GetFont` results (+material/shader/atlas size) and Fontarto black/white rule.
- Verification script locally tested OK against 0.97.12 export zip (17 TMP fonts, all shaders/atlases resolve, 96 files / 573 components fontType {0:426,1:30,2:82,3:32,4:3}); project-mode checks manifest/wrappers/all 30 locales/all 5 fonts/360 tables/965,545 entries/ja+zh-Hans sample text (will execute in CI).
- Build run `50664580415` (mode=build, head `d327ed4`, export `50658860288`, version 0.98.2) dispatched 18:40:39 UTC; in progress.

## 2026-12-20 18:47 UTC — direct audit of original 0.98.2 Mac bundles (text/font/color)
- Extracted original 0.98.2 Locale bundle `a1c0ae0d8f7d2f12172abde5734b6aec.bundle` from `mdrg-098/MDRG0.98.2-Mac.zip` (inside `My Dystopian Robot Girlfriend.app/Contents/Resources/Data/StreamingAssets/aa/StandaloneOSX/`) and parsed all 30 Locale MonoBehaviours with UnityPy: `m_SortOrder`/fallback/font metadata identical to 0.97.12: zh-Hans sort0 all->2a4888af (FallbackChinese), en sort1 (main 4b7e139a, comm 8ced35be, noto 09e6676c, font cf5c4917, mono 61675213), ja all->0f344255 (FallbackJapanese), ko all->435c9ca3, th all->2950939d, zh-Hant all->5f6029f5; pl/ru/sl/hu/tr/sk/cs/uk/vi/lv/ro fontarto->3e92723e (Fontaro2); el main->09e6676c + fontarto->3e92723e; others empty -> fallback en (Fontarto Fonarto). All font refs isEmpty=0 isInResourcesFolder=0 isMainAsset=1 assetLocalId=11400000, paths `Assets/ResourcesOutside/Fonts/...`.
- Original 0.98.2 vs 0.97.12 text tables (parsed original bundles UI_en a418819a, UI_ja f8c44650, UI_zh-Hans 561fc10c + shared UI 46c94153): shared UI keys 1489 -> 1527 (+38, 0 removed); UI_en 1488 -> 1526 (+38 diffs), Story +319 en / +317 zh-Hans, Items +145, Other +19..29, Common +2, Dialogue +1 (en) / +4 (ja); UI_Achievements unchanged (`Achievements\n`, `実績`, `成就\n`). Confirms 0.98.2 localization content is genuinely updated vs 0.97.12 and pipeline extraction (965,545 entries) reflects 0.98.2.
- Temporary extracted files removed; `mdrg-098/MDRG0.98.2-Mac.zip` still on disk (could be cleaned later if disk pressure).

## 2026-12-20 19:35 UTC — MDRG 0.98.2 IPA DELIVERED
- Build run `50664580415` (head `d327ed4`, mode=build) **success**: prerelease tag **`ios-build-19`** asset `MDRG-unsigned.ipa` (897,850,769 B); job log `/var/jb/tmp/opencode/job_mdrg_0982.log`.
- Diagnostics verify log (`/var/jb/tmp/opencode/diag_0982d/.../verify-localization-assets.log`): `RESULT: OK (107 checks/notes)` — original scripts unchanged; 17 TMP fonts all with material/shader/atlas; 30 locales resolve all 5 font types; locale->font mapping matches 0.97.12 baseline for all 30 locales; black-Fontarto locales ja/zh-Hans/ko/th/zh-Hant all 5 fonts -> Fallback*; tables 360 / 965,545 entries (101,871 SmartFormat); samples en `Achievements`, ja `実績`, zh-Hans `成就`; 196 files/1,232 LocalizeTextMeshProFont components fontType `{0:938,1:60,2:164,3:64,4:6}` (export==project). No baseline differences. Direct audit of original 0.98.2 Mac bundles confirmed same font/color rules and genuine text updates vs 0.97.12.
- Extract log: 30 locales, 14 shared tables, 360 table files, 965,545 entries (smart 101,871), 0 orphans, 88.8 MB resources. Prepare log: `_r`→`_R` 1,946 files, 5 WAV headers repaired, 87 songs + 87 clips wired, 53 plugin metas, all patches incl. ModCreatorPopup `groupPair`, Item NotNull alias.
- IPA validated `/var/jb/tmp/opencode/mdrg_validate_0982.log`: sha256 `f80fe36da901edb2a65d4c96d1df3fbc862e9549ea4ea99d3685233e997ae38e`, 897,850,769 B, 210 entries CRC OK, app `MyDystopianRobotGirlfriend.app`, bundle `com.incontinentcell.mdrg` version `0.98.2` build `1`, **min iOS 15.0** (Unity 6000.3.30f1 clamps 13.0 request to 15.0 under Xcode 26.6 SDK; harmless on iOS 16.5; validator updated accordingly), arm64 slice platform 2, UnityFramework 102 MB, global-metadata 13.18 MB with MdrgLocalizationBootstrap/MdrgLocalizationSettings/mdrg_loc//mdrg_music//LoadClipFromResources/MdrgTableProvider.
- Single canonical IPA moved to **`/var/jb/tmp/mdrg/MDRG.ipa`**; download temp dir removed. Next: user installs via TrollStore and checks device log for `[MDRG][Loc] self-test fonts:` lines (selected locale fonts/materials/shaders/atlases + Fontarto black/white rule).
