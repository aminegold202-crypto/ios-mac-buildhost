# Goddess UE rewrite plan (task.txt, started 2026-12-24 14:01 UTC)

User request: rewrite the last IPA's source code onto the original game engine (Unreal Engine).
- Do NOT touch/edit the native port sources (`/var/jb/tmp/goddess/native`); copy them instead.
- Do NOT use reflux-player.
- Build with GitHub (EpicGames/UnrealEngine access via linked GitHub account; GitHub macOS runners).
- Deliver unsigned IPA for TrollStore.

Workspace: `/var/jb/tmp/goddess/ue/` (git repo `aminegold1970-bot/DrunkenGoddess-UE-iOS`,
public). `legacy-native/Sources` = verbatim copy of native port Swift sources (reference only).

Engine: Unreal Engine 5.8.4 (`EpicGames/UnrealEngine` tag `5.8.4-release`, private repo,
accessible via the account's Epic link). Source tarball via codeload = 606 MB, extracts to 3.2 GB.

Build host: GitHub-hosted `macos-26-intel` runner (4 cores, 16 GB RAM, ~126 GB free, Xcode 26.6,
iOS 26.5 SDK). Live host via `ios-mac-buildhost` workflow + macssh (`/Users/runner/ue` = engine test dir,
`/Users/runner/dg-ue` = project copy).

## Units (deliverable units, each = one step when acceptance passes)

- U1 UE 5.8.4 source + GitDependencies Setup on GitHub runner
  - acceptance: source extracted + `./Setup.sh --force` rc=0.
- U2 iOS Shipping build of DrunkenGoddessUE (UBT via Build.sh) rc=0, arm64 binary present.
- U3 Package unsigned IPA from the UE build (UAT BuildCookRun -skipcook / manual bundle), artifact.
- U4 Port data core: TextDB/Res/FontBook (Core.swift) -> C++ Slate runtime boots, shows title screen
  from native Resources inside the UE app (loose resources in app bundle or downloaded).
- U5 WB widget layout engine (WB.swift/WBView.swift) -> C++ Slate.
- U6 Menus/title/difficulty flow.
- U7 Settings model + settings UI (v1.2).
- U8 Comics/dialogue/door flow.
- U9 Walk + bar scene (Bar*.swift renderer) on UE.
- U10 Match rules v1.2 (Rules.swift).
- U11 Match UI/cards (MatchUI/MatchCards/MatchFlowUI/MatchWorld).
- U12 Save data, movie/sound, version text.
- U13 Final IPA validation + delivery (canonical `/var/jb/tmp/dg/DrunkenGoddess.ipa`? keep one IPA).

## Evidence / notes

- 2026-12-24 14:09 UTC: first `git clone` attempt on Mac host failed (RPC curl 56 reset);
  switched to codeload tarball (curl --retry), 606,129,612 B, rc=0 at 14:26Z; extracted to
  `/Users/runner/ue/UnrealEngine-5.8.4-release` (3.2 GB) at 14:35Z; Setup.sh --force started 14:36:54Z.
- GitHub repo `aminegold1970-bot/DrunkenGoddess-UE-iOS` re-created public 14:29Z; skeleton pushed
  (`DrunkenGoddessUE.uproject`, Config, Source, legacy-native, .github/workflows/ue-ios.yml).
  Secret `UE_GH_TOKEN` set (user gh token, repo access to EpicGames/UnrealEngine) — never print.
- Old reflux-player-based repo (same name) was deleted before this task; its clone remains at
  `/var/jb/tmp/goddess/dg-ue-ios-work` (do not use reflux-player).
- Native port sources: 24 Swift files, 15,353 lines (~728 KB). Resources 499 MB (bar 323M, img 139M,
  fonts 29M, frames 4.9M, data 1.6M, text 1.4M, wb 592K).
- GitHub action runner specs (measured on live host): Intel i7-8700B 4 cores, 16 GB, macOS 26.7.3,
  Xcode 26.6, iOS SDK 26.5. Workflow job timeout max 6h (host2.yml uses 185 min).
