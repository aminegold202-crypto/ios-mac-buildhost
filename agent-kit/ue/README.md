# Drunken Goddess Reflux — Unreal Engine 5.8 iOS rewrite

Our own rewrite of the Drunken Goddess Reflux iOS port onto the original game engine
(Unreal Engine 5.8.4), made from the native iOS port sources (`legacy-native/Sources`,
copied verbatim for reference — the original native source tree is never modified).

- Engine: Unreal Engine 5.8.4 (source from `EpicGames/UnrealEngine`, tag `5.8.4-release`)
- Target: iOS (arm64, landscape), unsigned IPA for TrollStore
- Bundle: `com.pukey.drunkengoddessreflux`, version 1.0.2 (game v1.2)
- Build: GitHub Actions (`ue-ios.yml`) on GitHub-hosted macOS runners

This repository does not use reflux-player or any other third-party port.
All game data (fonts, images, text, widget layouts, bar scene data, films) comes from
our own native port's Resources, extracted from the player's own copy of the game.
