# Task UE03 — UE rewrite 03: audio engine, movie player, input & remote control

- **Unit:** UE03 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-3. **Report file:** `UE03_AUDIO_MOVIE_INPUT.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/AudioEngine.swift` (660 lines), `Sources/MovieView.swift` (99 lines), `Sources/InputRouter.swift` (205 lines), `Sources/DGControl.swift` (213 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGAudioEngine.h`, `DGAudioEngine.cpp`, `DGMoviePlayer.h`, `DGMoviePlayer.cpp`, `DGInputRouter.h`, `DGInputRouter.cpp`, `DGControl.h`, `DGControl.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `AudioEngine.swift` (BGM/SE/voice playback, looping, fade/ducking, volume scaling with settings, audio session/lifecycle hooks) into `UDGAudioEngine` using `UAudioComponent`/`UGameplayStatics`/SoundWave assets. Preserve sound IDs/names, channel semantics and settings interactions. Audio binaries are NOT in the Windows workspace → list exact missing files as `PENDING ASSET`.
- Translate `MovieView.swift` (movie file lookup/playback/layer/fit/callback, `DGPlatformSuspendable`) into `UDGMoviePlayer` + Slate/UMG video widget using UE MediaAssets (or documented UE equivalent); preserve `.mp4` naming, aspect/fit, close callback and suspend/resume.
- Translate `InputRouter.swift` (`DGInputRules` original touch constants, `DGInputRouter`, `DGTouchPointer`, `DGWindow`) into `FDGInputRouter` using UE Slate/touch + Enhanced Input. Keep exact coordinate mapping, thresholds, dead zones, gesture/tap behavior and pointer bookkeeping.
- Translate `DGControl.swift` (`DGRemoteTouchable`, `DGControlServer` remote touch/debug protocol) into `FDGControlServer`/interface using UE socket/HTTP or Slate event injection; preserve JSON protocol fields, touch ids/coords, start/stop behavior. Mark Mac-side remote verification `PENDING MAC`.
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- `context/evidence-ledger.md`, `context/v12-inventory.md`, `context/status.md` for original audio/film/input behavior; original sound/movie references in `Resources/data/Scripts.json`, `Resources/data/Game/**`, `Resources/text/**` voice/dialogue keys.
- Original touch constants referenced in `InputRouter.swift` comments and `context` evidence; verify every constant/coordinate transform.
- Missing audio binaries, `MP_MainGame_RunSkill` video and other film files are `PENDING ASSET` — do not fabricate; record exact paths/names required from original resources.
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE03_AUDIO_MOVIE_INPUT.md` early and often in `C:\agent-kit\UE03_AUDIO_MOVIE_INPUT.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
