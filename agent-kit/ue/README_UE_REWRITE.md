# UE 5.8 rewrite contract — 20-agent `#max` wave (2026-12-26; 27 UE tasks)

This folder is the Unreal Engine 5.8.4 iOS project skeleton for the Drunken Goddess
Reflux rewrite (`DrunkenGoddessUE`, module `DrunkenGoddessUE`, bundle
`com.pukey.drunkengoddessreflux`, app version 1.0.2, game data v1.2).

## What this wave is

The native iPhone port (`C:\agent-kit\Sources\*.swift`, 49 files, 27,755 lines) is the
current working implementation. Your task (`C:\agent-kit\TASK.md`, unit `UE01`–`UE27`)
rewrites an assigned slice of that Swift source into **Unreal Engine 5.8 C++** for iOS
and verifies every constant, formula, table, identifier, string and layout against the
**original game** data and evidence, so mistakes do not enter the UE code.

The wave uses the proven **20-agent** setup (`agent-1`…`agent-20`, model `#max`):
`UE01`–`UE13` are primary tasks; `UE14`–`UE20` are queued second tasks handled by
agents 1, 2, 3, 5, 10, 11 and 12 after their primary tasks complete; agents 14–18
take the cross-cutting tasks `UE21`–`UE25` (iOS build/config, data staging, debug
hooks, static verification harness, asset reference registry); agents 19–20 take
independent review/debug audit tasks `UE26`–`UE27` (cross-module integration/API
contract review; debug hook and self-test readiness audit).

- This is a **source rewrite**, not a report-only audit: write complete UE C++ files.
- Read `ORIGINAL_GAME_REFERENCE.md`, `C:\agent-kit\AGENTS.md`, `C:\agent-kit\SESSION_CONTEXT.md` and your task file before starting.
- Compare against original game data/evidence only. **Do NOT open or copy
  `reference/reflux-player/**`** — it is a third-party port and is explicitly excluded.
- The original native port sources (`C:\agent-kit\Sources`) are read-only reference;
  never edit them. Write only your task's listed UE files under
  `C:\agent-kit\ue\Source\DrunkenGoddessUE\`.
- Windows RDP has no Xcode, Swift, or UE engine installed: do static verification only
  (source consistency, grep/python checks). Mark compile, UBT, simulator, device and
  visual checks **PENDING MAC / PENDING UE BUILD** in your report. No fabricated output.

## C++ conventions (all UE files)

- Module: `DrunkenGoddessUE` (`ue/Source/DrunkenGoddessUE/`), UE 5.8 APIs.
- Prefix classes/structs with `DG` (e.g. `FDGTextDB`, `UDGSettings`, `FDGRulesTable`);
  headers `#pragma once`; include `"CoreMinimal.h"` (or lighter UE headers) first.
- Use UE types: `FString`, `FName`, `TArray`, `TMap`, `TSet`, `FVector2D`, `FVector`,
  `FVector4`, `FLinearColor`, `FSlateRect`, `FSlateBrush`, `FSlateFontInfo`, `TSharedPtr`,
  `TUniquePtr`, `FJsonObject`/`FJsonSerializer`, `UE_LOG(LogTemp, ...)`, `FTimerHandle`.
  Translate Swift `Codable` JSON models to explicit `FromJson`/`ToJson` helpers using
  `FJsonSerializer` (no external JSON library).
- UIKit→UE mapping:
  - `UIView`/`UILabel`/`UIImageView`/`UIControl` → `SWidget`/`SCompoundWidget` or
    `UUserWidget` classes + Slate paint (`FSlateDrawElement::MakeBox/MakeText/MakeLines/
    MakeGradient/MakeSpline`) with `FSlateBrush`/`FSlateFontInfo`.
  - `UIImage`/`UIColor`/`UIFont` → `UTexture2D`/`FSlateBrush`, `FLinearColor`,
    `FSlateFontInfo` (font files come from Resources/fonts on Mac; keep names/paths).
  - `CGRect`/`CGPoint`/`CGSize` → `FSlateRect`/`FVector2D`; `CGAffineTransform` →
    `FVector2D`/render transform or `FSlateRenderTransform`.
  - `MTKView`/Metal renderers (`BarRenderer`, `SearchRenderer`) → UE viewport/RHI or
    Slate/UMG 3D scene renderer classes; keep uniform structs, constants, shader math and
    material parameters intact as UE `F*Uniform` structs + documented UE material mapping;
    do not silently drop any uniform/shader behavior.
  - `UserDefaults` → `GConfig`/`UGameUserSettings` or JSON under Saved/; `AVAudioPlayer`
    → `UAudioComponent`/`UGameplayStatics::PlaySound2D`; `UIApplication` lifecycle →
    `UGameInstance`/`FPlatformMisc`/`FCoreDelegates`.
- **Preserve identifiers and data**: keep Swift/existing IDs, widget names, text keys,
  data table names, JSON keys, enum raw values, debug hooks (`DG_*` env vars → UE
  console variables/command-line switches with same names), and magic constants exactly
  unless original-game evidence requires a correction; if so document it.
- Do not invent assets or values. Missing binaries/assets (audio, films, textures) are
  disclosed as `PENDING ASSET`; missing evidence as `UNKNOWN`.
- No secrets/tokens, no GitHub repos/push/upload, no edits to `.agent/*`, `task*.txt`,
  `fuction.txt`, `overall.txt`, or other agents' UE files.

## Required report (workspace root `C:\agent-kit\<REPORT>.md`)

1. **Status** (complete / partial + what remains).
2. **File mapping & coverage**: each Swift source → UE target file; counts (lines/functions
   or types) with static evidence.
3. **Original-game comparison table**: `Swift file:line | UE file:line | original evidence
   (file + key/value) | match / fixed / disclosure`. List every mismatch found and fixed.
4. **Static checks run** (exact commands/results) and **PENDING MAC/UE BUILD** items.
5. **Residual gaps / PENDING ASSET / UNKNOWN / interface assumptions** for integration.
