# Task H02 — G01 audio: Settings volume / mute wiring + play-call audit (follow-up)

- **Unit:** H02 (overall-fidelity follow-up; NOT a G package, NOT part of v1.2 20-unit / F ledger; never count in task4 X/20)
- **Owner:** agent-2 (G01 owner). **Report file:** `H02_G01_AUDIO_VOLUME_AUDIT.md` (workspace root)
- **Canonical base:** main `ccb606a` — G01–G14 merged EXCEPT G03. Your workspace Sources were refreshed to `ccb606a`; ignore any older snapshot in old reports.

## Scope (edit only these files)
`Sources/AudioEngine.swift`, `Sources/Settings.swift`, `Sources/SettingsUI.swift` (volume/mute callbacks only).
Read-only: all other `Sources/*.swift`, `Resources/text` if present.

## Goals
1. **Settings volume matrix:** verify Master / Sound Effects / Music / Voice values are persisted (`Settings.swift`), updated live from `SettingsUI` sliders/toggles, and applied to `AudioEngine` gain/bus/mute on launch and on every change (100 → 0 → mute → restore). Check combine order and category multipliers (BGM/SE/voice) with `file:line` evidence; fix broken wiring.
2. **Play-call audit:** verify BGM/SE/voice playback callsites route through `AudioEngine.shared`; flag any direct `AVAudioPlayer`/stray audio use; verify missing-audio-binaries path logs once per cue and never crashes (PENDING ASSET — do not fake audio).
3. **Lifecycle:** confirm AVAudioSession setup + interruption/suspend handling in `PlatformLifecycle`/`AudioEngine` does not double-activate or leak; note anything needing Mac verification.
4. **Deliverable:** `H02_G01_AUDIO_VOLUME_AUDIT.md` with: settings wiring evidence table (`file:line`), play-call summary, fixes made (`file:line` + why), static checks, and a Mac wave-4 checklist (Settings Sound tab 100→0→mute, relaunch persistence, BGM/SE/voice log lines, missing-asset no-op logs).

## Rules / verification
- Work only in `C:\agent-kit`; never touch `.agent/queue.json`, `.agent/current-task.json`, task-progress files (`task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`); no GitHub repos/push/uploads; no secrets.
- Windows has no Swift/Xcode: static checks only (delimiter/identifier scan + API read). Mark compile/simulator checks **PENDING MAC**.
- Minimal evidence-backed edits only; no invented assets/behavior. Save report early/often; finish with a concise summary.
