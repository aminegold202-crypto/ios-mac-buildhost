# Task UE12 — UE rewrite 12: match world scene (MatchWorld.swift)

- **Unit:** UE12 (13-agent UE rewrite wave, model `#high`; 20 UE tasks across 13 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-12. **Report file:** `UE12_MATCH_WORLD.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#high`.
- **Assigned Swift sources (read-only):** `Sources/MatchWorld.swift` (692 lines).
- **UE target files (create/edit ONLY these, under `ue/Source/DrunkenGoddessUE/`):** `DGMatchWorld.h`, `DGMatchWorld.cpp`.
- **Read first:** `ue/README_UE_REWRITE.md`, `ue/ORIGINAL_GAME_REFERENCE.md`, and every assigned Swift source.

## Mission

Rewrite this slice of the native iOS port (`C:\agent-kit\Sources\*.swift`) into Unreal Engine 5.8 C++ for iOS in module `DrunkenGoddessUE`, and compare every constant, formula, identifier, string and layout against the **original game** data/evidence so mistakes do not enter the UE code. This is a complete source rewrite (write UE C++ files), not a report-only audit. Windows RDP has no Xcode/Swift/UE engine: verify statically and mark compile/build/simulator/device checks `PENDING MAC`.

## Required conversion

- Translate `MatchWorld.swift` (`DGPlane`, `DGSprite`, `MatchWorldView`: tray/board/bottles/glasses/shuffle/effects/camera views/hit testing `glassAtPoint`/`bottleAt`/touch handling, suspend/resume) into UE scene classes (`ADGMatchWorldActor`/`UDGMatchWorldComponent` + Slate/UMG drawables) preserving positions, timings, hit-test math and callbacks.
- Map 2D/3D drawing to UE Slate/UMG/RHI primitives or scene components; keep all asset names and animation constants. Document public API for MatchUI core/flow agents (13/14).
- Keep all UE files self-consistent: `#pragma once`, `CoreMinimal.h`, UE types (`FString`, `TArray`, `TMap`, `FVector2D`, `FLinearColor`, `FSlateBrush`, etc.), no `import UIKit`/Swift runtime/Foundation APIs. Replace UIKit views/controllers with Slate/UMG/UE services; preserve public API behavior needed by the other UE subsystems.

## Original-game comparison (mandatory)

Compare against the original game data/evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- `context/v12-inventory.md` (tray/glass/shuffle/effects/glassAtPoint/bottleAt/board), `context/evidence-ledger.md` (original UE rig/camera/lighting/bar scene reference), `reference/bar-json/bar_layout.json` (board/camera/light values where referenced) and `Resources/wb/WB_MainGame*.json` overlay anchors.
- Compare positions/timings/counts constants with original data/evidence; list every missing texture/asset as `PENDING ASSET` (not fabricated).
- Record a comparison table in the report: `Swift file:line | UE file:line | original evidence (file + key/value) | match / fixed / disclosure`. If original evidence conflicts with the Swift port, follow the original game and disclose the Swift discrepancy. If original evidence is unavailable on Windows, mark `PENDING MAC` / `PENDING ASSET` / `UNKNOWN` — never fabricate.

## Static verification & deliverables

- Write/update `UE12_MATCH_WORLD.md` early and often in `C:\agent-kit\UE12_MATCH_WORLD.md`; finish with a concise summary message. Required report sections: status; Swift→UE file/coverage mapping with counts; original-game comparison table; static checks (exact commands/results); PENDING MAC/PENDING ASSET/UNKNOWN; integration assumptions.
- Run static checks from `C:\agent-kit` with Python/PowerShell: file sizes/line counts, required UE includes/header guards, grep for forbidden UIKit/Swift leftovers (`UIKit`, `UIView`, `UIColor`, `UIImage`, `CGPoint`, `CGRect`, `import `), and Python/grep counts showing constants/tables/IDs/text keys from your Swift sources are present in the UE files (record every mismatch fixed).
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, or other agents' UE files; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
