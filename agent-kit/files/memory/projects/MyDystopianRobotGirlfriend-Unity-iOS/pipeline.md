# Pipeline & CI

## Workflows (`.github/workflows/`)
- `export.yml` — "AssetRipper export (Mac Mono)": `scripts/fetch_mac_build.py` downloads/extracts pinned macOS build (itch upload `9678137`); clones/builds `MeikoMei16/AssetRipper-CLI`, patches `ReferenceAssemblies.cs` so `"GameAssembly"` is a predefined assembly (decompiles game C# with `.cs.meta` GUIDs), runs AssetRipper `export --profile full-project`, uploads artifact **`mdrg-unity-export`**.
  - Known good export run: `50213768991` (artifact includes `mdrg/ExportedProject/` ~9.1k files, `mdrg/ExportedProject` 6,224,675-byte etc., `mac-managed.zip`).
- `decompile.yml` — "Decompile GameAssembly.dll": consumes the export artifact, runs `ilspycmd 11.3.0.10298` (artifact `mdrg-gameassembly-decompiled`; reference copy at `/var/jb/tmp/av43/decompiled/GameAssemblyProject` and `GameAssembly.single.cs`).
- `ios.yml` — **"iOS unsigned IPA (native Unity port)"** (current build pipeline).
  - Dispatch inputs: `mode` = `compile` (default) | `build`; `export_run_id` default `50213768991`; `bundle_id` default `com.incontinentcell.mdrg`; `version` `0.97.12`; `build_number` `1`; `runner` default `macos-26-intel` (options `macos-15-intel`, `macos-15`, `macos-26-intel`, `macos-26`, `macos-latest`).
  - Unity: version `6000.3.8f1`, changeset `1c7db571dde0`, installed via Unity CLI in CI with iOS module; caches: editor key `Unity-${UNITY_VERSION}-iOS-${runner.arch}-v2`, project Library key `Library-iOS-${runner.arch}-${EXPORT_RUN_ID}-v3`.
  - License: `Unity.Licensing.Client --activate-all` using repo secrets `UNITY_EMAIL`/`UNITY_PASSWORD` (or `UNITY_LICENSE` .ulf); returns seat in `if: always()` step.
  - Xcode: selects `/Applications/Xcode_16.4.app` first; on X64 macOS 26 runs `launchctl bootout/disable gui/$UID/com.apple.iconservices.iconservicesagent` (known Unity PNG import hang).
  - Downloads artifact `mdrg-unity-export` for `export_run_id` via `actions/download-artifact@v4` (`run-id`, `github-token`).
  - Runs `python3 scripts/prepare_project.py artifacts/mdrg-unity-export/mdrg-unity-export.zip UnityProject`.
  - `compile` mode: Unity batch `-nographics -buildTarget iOS -projectPath UnityProject` import/compile (35 min timeout; watcher kills after 720s log idle), then `-executeMethod ContentProbe.Run` (catalog + bundles probe).
  - `build` mode (after compile step): `-executeMethod iOSBuild.Build ... -buildPath build/iOS` (35 min timeout), patches Info.plist via PlistBuddy, runs `xcodebuild archive CODE_SIGNING_ALLOWED=NO`, packages Payload → `MDRG-unsigned.ipa`, uploads artifact `MDRG-iOS-unsigned`, creates/updates prerelease tag `ios-build-${run_number}` containing only the IPA, returns Unity license seat.
  - Always uploads artifacts: `content-probe-${run_attempt}` (from `UnityProject/content-probe`) and `unity-diagnostics-logs-${run_attempt}` (`unity-*.log`, `unity-sample.txt`, `prepare.log`).

## `scripts/prepare_project.py` (what it patches)
- Extracts `mdrg/ExportedProject/` from the export zip.
- Drops conflicting files: `UnityEngine.AdaptivePerformanceModule.dll`, `UnityEngine.UnityConsentModule.dll`, `UniTask.dll` (+ metas) from `Assets/Plugins`, plus both `Properties/AssemblyInfo.cs` (duplicate assembly attributes in merged Assembly-CSharp).
- Sets `Editor: enabled: 1` on all `Assets/Plugins/*.dll.meta` (AssetRipper exports them player-only; ~53 metas patched).
- Patches ILSpy artifacts in `Assets/Scripts/GameAssembly`: System.Numerics vs UnityEngine Vector/Quaternion/etc. ambiguities (insert aliases after usings so attributes stay attached), `Debug` alias, `System.IO.Compression.CompressionLevel` qualification, `EndKissing` local function moved into lambda in `CuddleBrainState.cs`/`GenericFuckBrainState.cs`/`NewInteractBrainState.cs`, `CowgirlBrainState.cs` named tuple elements, `ModsPopup.cs` shadowed `result`, `GameStaticGui.cs` ZString builder replaced with plain string.
- Overlays `overlay/` then `unity/`:
  - `overlay/Assets/Live2D/Cubism/Plugins/iOS/Release-iphoneos/libLive2DCubismCore.a` (+ meta GUID `c0de821965b980e438cbc814bcdb3ed6`) extracted from `CubismSdkForUnity-5-r.6.2.unitypackage`.
  - `overlay/Assets/Plugins/UniTask/Runtime/**` — UniTask 2.5.11 source restored (player DLL stripped compiler-only `AwaitOnCompleted` members; ILSpy compile failed otherwise).
  - `unity/Assets/Editor/iOSBuild.cs` and `ContentProbe.cs`.
- Verifies zero GUID collisions between overlay/unity metas and exported project.
- Keeps exported `Packages/manifest.json` (built-in modules only); plugins stay as DLLs under `Assets/Plugins` because scene/prefab YAML references plugin script GUIDs + fileIDs.

## Local paths
- Working clone: `/private/preboot/.../procursus/tmp/av43/native-repo` (same commit; untracked `scripts/music-map.json`).
- Fresh reference clone: `/private/preboot/.../procursus/tmp/opencode/mdrg-repo` (clean, `5f52b6d`).
  (Full prefix for both: `/private/preboot/F73F922D44842C7609726761D5CD4F843660B274DADD79668E187D07CE8F459D3D27308EEC95F4DF37DF6A85F03A70AE/dopamine-Vlpnqq/procursus/tmp/...`; `/var/jb` symlinks to `.../dopamine-Vlpnqq/procursus`.)
- Scratch/artifacts: `/var/jb/tmp/av43/` (`export-art2/mdrg-unity-export.zip`, `aabundles/` 369 MB of 151 unpacked `.bundle`, `logs-50272934885/`, `probe-art/`, `pkg-com.unity.*.tgz`, `pkgs/`, `decompiled/`, `native-repo/`, old wrapper `repo/`).
- Latest CI logs extracted at `av43/logs-50272934885/_temp/{unity-import.log,unity-probe.log,unity-sample.txt,unity-activation.log}` and `.../prepare.log`.
- Push pattern: `TOKEN="$(gh auth token)" && git -c http.postBuffer=524288000 -c http.version=HTTP/1.1 -c credential.https://github.com.helper= push "https://x-access-token:${TOKEN}@github.com/aminegold1970-bot/MyDystopianRobotGirlfriend-Unity-iOS.git" HEAD:main` (git identity `aminegold1970-bot` / `aminegold1970-bot@users.noreply.github.com`). Never echo token.
- Trigger run: `gh workflow run ios.yml --repo aminegold1970-bot/MyDystopianRobotGirlfriend-Unity-iOS -f mode=compile -f export_run_id=50213768991 -f runner=macos-26-intel`.

## Gotchas
- GitHub Actions caches: Unity editor cache ~5.5 GB; Library cache persisted after runs (`Library-iOS-x64-...`), restoring took ~5 min on first runs.
- `ios.yml` concurrency group `ios-${ref}-${mode}`, `cancel-in-progress: false`.
- Repo has `UNITY_EMAIL` + `UNITY_PASSWORD` secrets (copied from `ApostateVerity-iOS`).
- User dislikes action runs getting stuck silently; workflow prints heartbeat progress every 15s.
