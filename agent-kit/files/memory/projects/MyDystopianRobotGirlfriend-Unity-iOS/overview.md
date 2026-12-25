# My Dystopian Robot Girlfriend — native Unity iOS port

## Identity
- Game: **My Dystopian Robot Girlfriend** (`!Ω Factorial Omega`), Incontinent Cell, **v0.97.12**
- Engine: Unity **6000.3.8f1** (some exported collections 6000.3.6f1); source is the **macOS Mono build** (itch.io upload ID `9678137`, ~587 MB zip). `Managed/GameAssembly.dll` is a managed PE (4,062,208 bytes) with real C# code; `MonoBleedingEdge` present — NOT IL2CPP.
- Repo: https://github.com/aminegold1970-bot/MyDystopianRobotGirlfriend-Unity-iOS (public, default `main`)
- Account: GitHub `aminegold1970-bot` (`gh` CLI authenticated; never persist tokens)
- Bundle ID `com.incontinentcell.mdrg`, version `0.97.12`, min iOS `13.0`, portrait disabled / landscape left+right, Metal only, IL2CPP, .NET Framework (`NET_Unity_4_8`), stripping disabled, color space Gamma.

## Objective
- Build a **playable native Unity iOS port** as an **unsigned IPA** via GitHub Actions, published as a GitHub prerelease (IPA only, **do not zip with dSYMs**), installable with TrollStore on the user's iPhone 12,8 (iOS 16.5, arm64).
- User rejected the earlier WebGL/WKWebView wrapper for this port: "i want native unity port not web i want just like prevus project".

## Related repos
- `aminegold1970-bot/MyDystopianRobotGirlfriend-iOS` — working WebGL wrapper fallback. Release `ios-build-2` / tag `ios-build-2` has `MDRG-unsigned.ipa` (355,191,730 bytes, sha256 `cec0149689d6b985d9fec330de54cd3db10b1583dbcd9749bdabeff5cf672875`), installed and runtime-verified on device. Keep intact as fallback.
- `aminegold1970-bot/ApostateVerity-iOS` — earlier successful native Unity iOS port; source of the CI/license/build recipe (`/var/jb/tmp/av43/apostate-ios.yml`) and originally held Unity secrets (migrated here; temp `assetripper-ios-poc.yml` workflow/branch may still exist there).
- Scripts in this repo's workflow were adapted from those projects; `scripts/fetch_mac_build.py`, `scripts/prepare_project.py`, `unity/Assets/Editor/{iOSBuild,ContentProbe}.cs`, `overlay/`.

## Current status (completed 2026-12-18 ~16:00 UTC)
- Latest commit: `5f52b6d` "Qualify DeflateStream CompressionLevel explicitly".
- Mac host access notes: see `mac-access.md` (helpers `/var/jb/tmp/av43/macssh`, `macssh-pub`). Never store the Mac password or tokens.
- CI run `50312120502` (mode=build, commit `5f52b6d`) **success** (49m41s): prerelease **`ios-build-6`** published with `MDRG-unsigned.ipa` (564,856,924 bytes) — https://github.com/aminegold1970-bot/MyDystopianRobotGirlfriend-Unity-iOS/releases/download/ios-build-6/MDRG-unsigned.ipa
- Progress set to 100. Next: user installs via TrollStore and reports device bugs/screenshots.
- See `pipeline.md`, `content-recovery.md`, `status.md` in this folder for build recipe and history.

## User expectations / working rules
- All heavy builds/exports run on **GitHub Actions**, never on the phone (on-device `arcli export full-project` previously exhausted RAM and crashed apps).
- User wants progress updates: keep `/var/jb/tmp/av43/progress-pct` + `progress-note` accurate via `set-progress.sh`; `task.txt` shows current task and `overall.txt` shows overall port % (old `mdrg-progress*` files retired 2026-12-20).
- Keep files/work under `/var/jb` (`/var/jb/tmp/av43` is the main scratch dir). Do not create files outside `/var/jb`; no `.DS_Store`/temp files committed.
- User communicates in short, direct messages and checks progress frequently.
- Never store secret values in memory files (only names: repo secrets `UNITY_EMAIL`, `UNITY_PASSWORD`, optional `UNITY_LICENSE`).
