# Content recovery (Addressables / Localization / Audio)

## Export facts
- Exported project has `Assets/StreamingAssets/aa/StandaloneOSX/*.bundle` (151 bundles, ~386 MB), `aa/catalog.bin` (129,439 bytes), `aa/settings.json` (Addressables `2.8.1`, catalog path `{UnityEngine.AddressableAssets.Addressables.RuntimePath}/catalog.bin`).
- Exported Localization assets are **empty placeholders** (~400 bytes): `Assets/Game/Localization/Tables/*/*.asset` (464 files, 13 tables × locales), `Assets/Game/Localization/Locale/*.asset` (30), `Assets/MonoBehaviour/Localization Settings.asset` (GUID `5415dc236de378246b0bb92580349c74`); no `AddressableAssetsData` or `Resources/LocalizationSettings.asset`. Real data is inside the bundles.
- Useful GUIDs: SharedTableData collections e.g. Blog `0e85b08855f694a79b8055fab48ff580`, Comments `2f418bb0af6674f619d489fe8ff6c2e7`.
- Only 4 decompiled files use Addressables: `SoundSingleton.cs`, `MusicWithInfo.cs`, `AudioClipWrapperAddressables.cs`, `ModdableTable.cs`. `LOC.cs` uses `TABLE_GUID` (`Guid` TableReference) + `LocalizationSettings.StringDatabase.GetTableAsync/GetLocalizedStringAsync`.
- `ModdableTable.PrepareModdableTable` clears/resets the `Moddable` table + SharedData for every locale on startup.
- Game audio also separately exported as `.ogg`/`.wav`: 253 files, 465.9 MB (incl. `Assets/ResourcesOutside/Music` 343 MB, `Resources/soundslong` 115 MB, `Resources/sounds` 7 MB); 87 AudioClip bundles contain FSB5 streams (~340.8 MB) — do not duplicate unnecessarily.

## Probe results (run 50272934885, compile mode)
- `ContentProbe` (`unity/Assets/Editor/ContentProbe.cs`) dumped `content-probe/{catalog.txt,bundles.txt,assets.txt}` (copied to `av43/probe-art/`):
  - `catalog.txt`: 2,210 lines / 1,288 keys; `ContentCatalogData.LoadFromFile` + `CreateCustomLocator` worked via reflection.
  - All 151 bundles `OK` in `AssetBundle.LoadFromFile`; **87 bundles expose 1 `UnityEngine.AudioClip` each**; **64 non-audio bundles report `OK 0` assets** via `LoadAllAssets` (likely stripped/mismatched script classes; raw SerializedFile parsing is needed).
- `catalog-assets.json` (from catalog): 551 assets = 390 `UnityEngine.Localization.Tables.StringTable`, 87 `UnityEngine.AudioClip` (labels `Music2` 52, `Music1` 35), 30 `Locale`, 30 `AssetTable`, 14 `SharedTableData`; 150 bundles referenced directly (+ metadata bundle).

## Raw bundle decoding already done (no Unity needed)
- Scripts in `av43/`: `unityparse.py` (parses bundle/SerializedFile) and `extract_localization.py` (decodes MonoBehaviour objects from the 64 non-audio bundles listed in `non-audio-bundles.json`).
- Output `av43/extract_localization.py` run produced **`av43/loc-dump.json`** (331 MB, written 11:36): 64 bundles, counts = **420 StringTableOrAssetTable, 30 Locale, 14 SharedTableData**; structure `{bundles:{bundle:{nodes,objects:[{path_id,class,byte_size,type_id,script_ptr,data}]}},counts,used_mismatch}`.
- `used_mismatch` check included (should confirm 0). Classify StringTable vs AssetTable using the 390 vs 30 catalog split (probably bundle/asset name mapping from `catalog-assets.json`).

## UPM package tarballs downloaded in av43 (available if needed)
- `pkg-com.unity.localization-1.5.14.tgz`, `pkg-com.unity.addressables-2.8.1.tgz`, `pkg-com.unity.inputsystem-1.18.0.tgz`, `pkg-com.unity.burst-1.8.31.tgz`, `pkg-com.unity.collections-2.7.1.tgz`, `pkg-com.unity.mathematics-1.3.3.tgz`, `pkg-com.unity.2d.animation-13.0.6.tgz`, `pkg-com.unity.2d.common-12.0.4.tgz`, `pkg-com.unity.scriptablebuildpipeline-2.5.2.tgz`.
- Current approach keeps exported plugin DLLs (`Unity.Localization.dll` meta GUID `76ad3cbe9d98d83f7de53e0a92768023`, `Unity.Addressables.dll`, etc.) and built-in-module-only `Packages/manifest.json` to preserve thousands of plugin script references.

## Open reconstruction problem
1. Convert `loc-dump.json` into real Unity `.asset` files (StringTable with `m_TableData` entries referencing SharedTableData entry IDs, AssetTable, Locale with `m_LocaleName`/`m_Identifier`, SharedTableData) OR patch runtime loading to use dumped JSON; must preserve table collection GUIDs so `LOC.cs`/`LocalizedStringReference` resolve.
2. Create a working `LocalizationSettings` asset (startup selectors etc.) or initialize StringDatabase/LocalizationSettings in code; current exported asset is empty/invalid.
3. Audio: Addressables `AssetReferenceT<AudioClip>` (87 music clips) vs already-exported ogg/wav files; music-map.json maps MusicWithInfo assets/names to ogg paths. Decide whether to emit iOS Addressables bundles (needs content build) or replace 4 call sites / repoint `AssetReference` to `AudioClip` references in assets or Resources.
4. Then run `ios.yml` `mode=compile` to verify, then `mode=build` → archive → `MDRG-unsigned.ipa` release, install via TrollStore and test on device.
