import AVFoundation
import UIKit
import QuartzCore

// MARK: - Audio engine (G01)
//
// Evidence: original UE audio layer recovered from the shipped game:
//   DGUI.cpp:333-363   Vol()/SE()/Tune()/BGM()/BaseBGM()/EventBGM()/EventBGMEnd()/StopBGM()/
//                      MusicLevel()/ScriptEnds()/ApplyVolumes()/MovieSound()
//   DGScript.cpp:275-343  Sound()/PlaySE()/VoiceStop()/Speak()/Say() (voice routing + NoVoice)
//   DGScript.cpp:730-733  StopBGM/PlayBGM/SetBGMVolume script commands
//   DGMatch.cpp:65-79,127,200,441-445  SearchMusic()/Music()/SwitchPhase/result StopBGM+resume
//   DGMenus.cpp:155,185,196,505,535,541-542  title bgm010 / StopBGM(3) / DoorBell / game menu SEs
//   DGScreen.cpp:46,62,225,324  UDGButton click/focus sounds (ClickButton/FocusButton defaults)
//
// Asset layout: Resources/audio/<Category>_<cue>.<ext> (see docs/AUDIO_ASSET_MANIFEST.md and
// scripts/extract_audio.py). Cue names are the original UE asset names (DGScript.cpp:277-278:
// '-' -> '_', leading "SC_" stripped, MainGame_Board_Count_Up -> RoundCountUp). Lookup order for
// generic SE names mirrors Sound(): SE/ -> Voice/ -> ME/ -> BGM/.
//
// Missing assets: play nothing, never synthesize a tone or substitute another cue, and log
// "Audio: missing asset <cue>" exactly once per cue (dgLog writes dg.log + NSLog).
// Optional DG_AUDIO_DIR environment variable points at an extracted audio directory (simulator /
// runtime verification without rebuilding the bundle).

final class AudioEngine: NSObject {
    static let shared = AudioEngine()

    enum Category { case bgm, se, voice }

    /// One playing AVAudioPlayer plus envelope/volume bookkeeping.
    private final class Slot {
        let player: AVAudioPlayer
        let cue: String
        let category: Category
        var gain: Float                 // cue volume: PlaySE V / music Level
        var fadeGain: Float = 1         // fade-in/out envelope 0...1
        var isFading = false
        var fadeFrom: Float = 1
        var fadeTo: Float = 1
        var fadeStart: CFTimeInterval = 0
        var fadeDur: CFTimeInterval = 0
        var stopWhenDone = false
        var named: String? = nil
        var ui: Bool = false
        var pausedByEngine = false
        var started = false

        init(player: AVAudioPlayer, cue: String, category: Category, gain: Float) {
            self.player = player
            self.cue = cue
            self.category = category
            self.gain = gain
        }
    }

    private struct Tune {
        var name: String = ""
        var fadeIn: Float = 0
        var fadeOut: Float = 0
        var keep: Bool = false
        var loop: Bool = true
    }

    // Settings mirror (DGUI::Vol = VolMaster/100 * row/100).
    private var volMaster: Float = 1
    private var volBGM: Float = 1
    private var volSE: Float = 1
    private var volVoice: Float = 1
    private var settingsLoaded = false

    // Tune state (UDGUI::Base/Event/EventOwner/Level/LevelDur/LevelOwner/Music/MusicName/MusicT0).
    private var baseTune = Tune()
    private var eventTune = Tune()
    private var eventOwner: UInt = 0
    private var level: Float = 1
    private var levelDur: Float = 0.3
    private var levelOwner: UInt = 0
    private var bgmSlot: Slot? = nil
    private var bgmName: String = ""
    private var bgmStartedAt: CFTimeInterval = 0

    private var slots: [Slot] = []
    private var currentVoice: Slot? = nil
    private var fadeTimer: Timer? = nil

    private var backgroundPaused = false
    private var sessionInterrupted = false
    private var gamePaused = false
    private var pausedAt: CFTimeInterval = 0
    private var wasSuspended = false

    private var missingLogged = Set<String>()
    private var loadFailedLogged = Set<String>()
    private var activationFailLogged = false

    private static let assetExtensions = ["wav", "m4a", "caf", "aiff", "aif", "mp3"]

    // MARK: lifecycle

    private override init() {
        super.init()
        configureSession()
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(onInterruption(_:)), name: AVAudioSession.interruptionNotification, object: nil)
        nc.addObserver(self, selector: #selector(onWillResignActive(_:)), name: UIApplication.willResignActiveNotification, object: nil)
        nc.addObserver(self, selector: #selector(onDidBecomeActive(_:)), name: UIApplication.didBecomeActiveNotification, object: nil)
    }

    private func configureSession() {
        // G14's PlatformLifecycle configures and activates the same .playback session from
        // AppDelegate (main.swift:14). If it has already configured the session, only make sure it
        // is active (through G14 so its audioActive flag stays truthful). If the engine is first
        // touched before PlatformLifecycle.start() (e.g. a debug-title launch whose view loads
        // during window setup), configure the session here; PlatformLifecycle.start() later
        // re-applies the identical category/mode/options and takes over tracking.
        if PlatformLifecycle.shared.audioConfigured {
            ensureSessionActive()
            return
        }
        let s = AVAudioSession.sharedInstance()
        do {
            // A game mixes nothing else: playback category keeps audio going with the ringer switch
            // silent, and the audio session is marked active for the lifetime of the app.
            try s.setCategory(.playback, mode: .default, options: [])
            try s.setActive(true)
        } catch {
            dgLog("Audio: session setup failed \(error.localizedDescription)\n")
        }
    }

    /// Reactivates the shared session unless G14 already reports it active. Once G14 has configured
    /// the session (PlatformLifecycle.start()), activation goes through it so its `audioActive`
    /// flag stays truthful (otherwise its didEnterBackground deactivation would be skipped).
    @discardableResult
    private func ensureSessionActive() -> Bool {
        if PlatformLifecycle.shared.audioActive { return true }
        if PlatformLifecycle.shared.audioConfigured {
            PlatformLifecycle.shared.activateAudioSession()
            return PlatformLifecycle.shared.audioActive
        }
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            activationFailLogged = false
            return true
        } catch {
            if !activationFailLogged {
                activationFailLogged = true
                dgLog("Audio: session activate failed \(error.localizedDescription)\n")
            }
            return false
        }
    }

    /// An interruption that ended without AVAudioSessionInterruptionOptionKey.shouldResume keeps
    /// the engine's players paused on the inactive session (iOS asked the app not to auto-resume).
    /// The next playback request — or a foreground-active transition — reactivates it instead.
    private func resumeAfterInterruptionIfNeeded() {
        if sessionInterrupted && !backgroundPaused && ensureSessionActive() {
            sessionInterrupted = false
            updateSuspension()
        }
    }

    // MARK: helpers

    /// DGScript.cpp:277-278 Sound(): '-' -> '_', strip leading "SC_", alias board count-up.
    static func normalizeCueName(_ raw: String) -> String {
        var n = raw.replacingOccurrences(of: "-", with: "_")
        if n.hasPrefix("SC_") { n.removeFirst(3) }
        if n == "MainGame_Board_Count_Up" { n = "RoundCountUp" }
        return n
    }

    /// Last path component of a UE object path, e.g. /Game/Bacchus/Audio/SE/ClickButton -> ClickButton.
    static func nameFromResource(_ path: String) -> String? {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        let parts = trimmed.split(separator: "/")
        guard let last = parts.last else { return nil }
        let n = String(last)
        return n.isEmpty ? nil : n
    }

    private func findAssetURL(_ cue: String) -> URL? {
        if let dir = ProcessInfo.processInfo.environment["DG_AUDIO_DIR"], !dir.isEmpty {
            for ext in AudioEngine.assetExtensions {
                let p = (dir as NSString).appendingPathComponent(cue + "." + ext)
                if FileManager.default.fileExists(atPath: p) { return URL(fileURLWithPath: p) }
            }
        }
        for ext in AudioEngine.assetExtensions {
            if let u = Bundle.main.url(forResource: cue, withExtension: ext, subdirectory: "audio") { return u }
        }
        for ext in AudioEngine.assetExtensions {
            if let u = Bundle.main.url(forResource: cue, withExtension: ext) { return u }
        }
        return nil
    }

    private func logMissing(_ cue: String) {
        if missingLogged.contains(cue) { return }
        missingLogged.insert(cue)
        dgLog("Audio: missing asset \(cue)\n")
    }

    private func makePlayer(url: URL, cue: String) -> AVAudioPlayer? {
        do {
            let p = try AVAudioPlayer(contentsOf: url)
            p.prepareToPlay()
            return p
        } catch {
            if !loadFailedLogged.contains(cue) {
                loadFailedLogged.insert(cue)
                dgLog("Audio: failed to load \(cue) (\(error.localizedDescription))\n")
            }
            return nil
        }
    }

    // MARK: settings volumes

    /// UDGUI::ApplyVolumes / Vol(). Called on Settings.apply and on first playback.
    func reloadVolumes() {
        let s = Settings.shared
        volMaster = max(0, min(1, Float(Settings.clamp(s.value(.volMaster), for: .volMaster)) / 100))
        volBGM = max(0, min(1, Float(Settings.clamp(s.value(.volBGM), for: .volBGM)) / 100))
        volSE = max(0, min(1, Float(Settings.clamp(s.value(.volSE), for: .volSE)) / 100))
        volVoice = max(0, min(1, Float(Settings.clamp(s.value(.volVoice), for: .volVoice)) / 100))
        settingsLoaded = true
        for slot in slots { applyVolume(slot) }
    }

    private func ensureVolumes() {
        if !settingsLoaded { reloadVolumes() }
    }

    private func applyVolume(_ slot: Slot) {
        let categoryGain: Float
        switch slot.category {
        case .bgm: categoryGain = volMaster * volBGM * slot.gain
        case .se: categoryGain = volMaster * volSE * slot.gain
        case .voice: categoryGain = volMaster * volVoice * slot.gain
        }
        // Zero volume anywhere in the chain silences the category (no .0001 floor on the phone).
        slot.player.volume = max(0, min(1, categoryGain * slot.fadeGain))
    }

    // MARK: fades

    private func ensureTimer() {
        if fadeTimer != nil { return }
        let t = Timer(timeInterval: 1.0 / 30.0, target: self, selector: #selector(fadeTick), userInfo: nil, repeats: true)
        RunLoop.main.add(t, forMode: .common)
        fadeTimer = t
    }

    private func startFade(_ slot: Slot, to: Float, duration: TimeInterval, stopWhenDone: Bool) {
        if duration <= 0.0001 {
            slot.isFading = false
            slot.stopWhenDone = false
            slot.fadeGain = max(0, min(1, to))
            applyVolume(slot)
            if stopWhenDone { stopSlot(slot) }
            return
        }
        slot.isFading = true
        slot.fadeFrom = slot.fadeGain
        slot.fadeTo = max(0, min(1, to))
        slot.fadeStart = CACurrentMediaTime()
        slot.fadeDur = duration
        slot.stopWhenDone = stopWhenDone
        ensureTimer()
    }

    @objc private func fadeTick() {
        if backgroundPaused || sessionInterrupted { return }
        let now = CACurrentMediaTime()
        var hasFading = false
        var i = slots.count - 1
        while i >= 0 {
            let slot = slots[i]
            if slot.isFading {
                if slot.pausedByEngine {
                    hasFading = true
                    i -= 1
                    continue
                }
                let t = max(0, min(1, Float((now - slot.fadeStart) / max(slot.fadeDur, 0.0001))))
                slot.fadeGain = slot.fadeFrom + (slot.fadeTo - slot.fadeFrom) * t
                applyVolume(slot)
                if t >= 1 {
                    slot.isFading = false
                    if slot.stopWhenDone { stopSlot(slot); i -= 1; continue }
                } else {
                    hasFading = true
                }
            }
            i -= 1
        }
        // Prune one-shots that finished naturally (and any faded-out slot removed above).
        var j = slots.count - 1
        while j >= 0 {
            let slot = slots[j]
            if slot.category != .bgm && !slot.isFading && !slot.pausedByEngine && slot.started && !slot.player.isPlaying {
                slots.remove(at: j)
                if currentVoice === slot { currentVoice = nil }
            }
            j -= 1
        }
        if !hasFading && slots.isEmpty {
            fadeTimer?.invalidate()
            fadeTimer = nil
        }
    }

    private func stopSlot(_ slot: Slot) {
        slot.player.stop()
        slot.isFading = false
        slot.stopWhenDone = false
        if let idx = slots.firstIndex(where: { $0 === slot }) { slots.remove(at: idx) }
        if bgmSlot === slot { bgmSlot = nil }
        if currentVoice === slot { currentVoice = nil }
    }

    // MARK: pause / app lifecycle / interruption

    private var suspended: Bool { backgroundPaused || sessionInterrupted || gamePaused }

    private func shouldPause(_ slot: Slot) -> Bool {
        if backgroundPaused || sessionInterrupted { return true }
        if gamePaused && (slot.category == .bgm || slot.category == .voice) { return true }
        return false
    }

    /// U14 game-menu pause: freezes BGM/voice like UGameplayStatics::SetGamePaused; UI SE still plays.
    func setGamePaused(_ paused: Bool) {
        if gamePaused == paused { return }
        gamePaused = paused
        updateSuspension()
    }

    @objc private func onWillResignActive(_ note: Notification) {
        backgroundPaused = true
        updateSuspension()
    }

    @objc private func onDidBecomeActive(_ note: Notification) {
        backgroundPaused = false
        // G14 deactivates the session on didEnterBackground; make sure it is active again before
        // players are resumed, regardless of which observer runs first. If activation fails while
        // an interruption is still in force, keep the slots paused until a retry succeeds.
        if ensureSessionActive() { sessionInterrupted = false }
        updateSuspension()
    }

    @objc private func onInterruption(_ note: Notification) {
        guard let info = note.userInfo,
              let raw = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        switch type {
        case .began:
            sessionInterrupted = true
            updateSuspension()
        case .ended:
            let optRaw = (info[AVAudioSessionInterruptionOptionKey] as? UInt) ?? 0
            let shouldResume = AVAudioSession.InterruptionOptions(rawValue: optRaw).contains(.shouldResume)
            if shouldResume || PlatformLifecycle.shared.audioActive {
                if PlatformLifecycle.shared.audioActive || ensureSessionActive() {
                    sessionInterrupted = false
                    updateSuspension()
                } else {
                    dgLog("Audio: interruption ended but session could not be activated; audio held\n")
                }
            } else {
                // No shouldResume: do not reactivate behind the system's back and do not call
                // play() on an inactive session. Stay paused until the app is active again or a
                // later playback request arrives (resumeAfterInterruptionIfNeeded).
                dgLog("Audio: interruption ended without shouldResume; audio held\n")
            }
        @unknown default:
            break
        }
    }

    private func updateSuspension() {
        let now = CACurrentMediaTime()
        let nowSuspended = suspended
        if nowSuspended != wasSuspended {
            if nowSuspended {
                pausedAt = now
            } else {
                let delta = now - pausedAt
                if delta > 0 {
                    for s in slots where s.isFading { s.fadeStart += delta }
                }
            }
            wasSuspended = nowSuspended
        }
        for s in slots {
            if shouldPause(s) {
                if !s.pausedByEngine {
                    s.pausedByEngine = true
                    if s.player.isPlaying { s.player.pause() }
                }
            } else if s.pausedByEngine {
                s.pausedByEngine = false
                if s.started { s.player.play() }
            }
        }
    }

    // MARK: BGM (UDGUI::Tune + BaseBGM/EventBGM/BGM/MusicLevel/StopBGM)

    private func tune(out: Float) {
        ensureVolumes()
        let e = eventTune.name.isEmpty ? baseTune : eventTune
        if e.name == bgmName, let cur = bgmSlot, cur.player.isPlaying || cur.pausedByEngine { return }
        let now = CACurrentMediaTime()
        let was = now - bgmStartedAt
        let old = bgmSlot
        let on: Bool = {
            guard let o = old else { return false }
            return o.player.isPlaying || o.pausedByEngine
        }()
        let outDur = out < 0 ? e.fadeOut : out
        bgmSlot = nil
        if let o = old {
            if outDur > 0.0001 {
                startFade(o, to: 0, duration: TimeInterval(outDur), stopWhenDone: true)
            } else {
                stopSlot(o)
            }
        }
        bgmName = e.name
        if e.name.isEmpty { return }
        let cue = "BGM_" + AudioEngine.normalizeCueName(e.name)
        guard let url = findAssetURL(cue) else {
            logMissing(cue)
            return
        }
        guard let p = makePlayer(url: url, cue: cue) else { return }
        p.numberOfLoops = e.loop ? -1 : 0
        var from: TimeInterval = 0
        if e.keep && on && p.duration > 0 {
            let w = was.truncatingRemainder(dividingBy: p.duration)
            from = w < 0 ? 0 : w
        }
        if from > 0 { p.currentTime = min(from, max(0, p.duration - 0.01)) }
        bgmStartedAt = CACurrentMediaTime() - from
        let slot = Slot(player: p, cue: cue, category: .bgm, gain: level)
        bgmSlot = slot
        startSlot(slot, fadeIn: e.fadeIn)
    }

    /// UDGUI::BGM: new base tune, clears event, resets MusicLevel to 1.
    func playBGM(_ name: String, fade: Float = 1) {
        eventTune = Tune()
        eventOwner = 0
        levelOwner = 0
        level = 1
        baseBGM(name, fadeIn: fade, fadeOut: fade, keep: false)
    }

    /// UDGUI::BaseBGM.
    func baseBGM(_ name: String, fadeIn: Float = 1, fadeOut: Float = 1, keep: Bool = false) {
        resumeAfterInterruptionIfNeeded()
        var t = Tune()
        t.name = name; t.fadeIn = fadeIn; t.fadeOut = fadeOut; t.keep = keep; t.loop = true
        baseTune = t
        if eventTune.name.isEmpty { tune(out: -1) }
        baseTune.keep = false
    }

    /// UDGUI::EventBGM.
    func eventBGM(_ name: String, fadeIn: Float = 1, fadeOut: Float = 1, loop: Bool = true, owner: UInt = 0) {
        resumeAfterInterruptionIfNeeded()
        var t = Tune()
        t.name = name; t.fadeIn = fadeIn; t.fadeOut = fadeOut; t.keep = false; t.loop = loop
        eventTune = t
        eventOwner = owner
        tune(out: -1)
    }

    /// UDGUI::EventBGMEnd (owner 0 ends any event).
    func eventBGMEnd(fadeOut: Float = -1, owner: UInt = 0) {
        if eventTune.name.isEmpty { return }
        if owner != 0 && owner != eventOwner { return }
        let out = fadeOut < 0 ? eventTune.fadeOut : fadeOut
        eventTune = Tune()
        eventOwner = 0
        tune(out: out)
    }

    /// UDGUI::StopBGM: stops both tunes with a fade.
    func stopBGM(fade: Float = 3) {
        baseTune = Tune()
        eventTune = Tune()
        eventOwner = 0
        tune(out: fade)
    }

    /// UDGUI::MusicLevel.
    func musicLevel(_ v: Float, duration: Float = 0.3, owner: UInt = 0) {
        level = max(0, v)
        levelDur = duration
        levelOwner = owner
        if let b = bgmSlot {
            b.gain = level
            applyVolume(b)
        }
    }

    /// UDGUI::ScriptEnds.
    func scriptEnds(_ owner: UInt) {
        if owner == 0 { return }
        eventBGMEnd(fadeOut: -1, owner: owner)
        if levelOwner == owner { musicLevel(1, duration: levelDur, owner: 0) }
    }

    /// DGScript.cpp:731 PlayBGM command: strip _Once / SC_, event BGM unless _Once.
    func scriptPlayBGM(_ asset: String, fadeIn: Float = 1, fadeOut: Float = 1, keepAfterScript: Bool = false, owner: UInt = 0) {
        var b = asset
        var once = false
        if b.hasSuffix("_Once") { once = true; b = String(b.dropLast(5)) }
        if b.hasPrefix("SC_") { b = String(b.dropFirst(3)) }
        // DGScript.cpp:731: owner is 0 when bKeepAfterScriptEnd is true (ScriptEnds must not stop it),
        // else the current run id so UDGUI::ScriptEnds stops the event tune.
        eventBGM(b, fadeIn: fadeIn, fadeOut: fadeOut, loop: !once, owner: keepAfterScript ? 0 : owner)
    }

    // MARK: SE / voice

    private func startSlot(_ slot: Slot, fadeIn: Float) {
        slots.append(slot)
        slot.started = true
        slot.fadeGain = fadeIn > 0.0001 ? 0 : 1
        applyVolume(slot)
        if shouldPause(slot) {
            slot.pausedByEngine = true
        } else {
            slot.player.play()
        }
        if fadeIn > 0.0001 {
            startFade(slot, to: 1, duration: TimeInterval(fadeIn), stopWhenDone: false)
        }
        ensureTimer()
    }

    /// UDGUI::SE / DGScript PlaySE(Sound,V,...): resolves SE -> Voice -> ME -> BGM.
    /// A cue found under Voice/ uses the Voice volume category (DGScript.cpp:285-288).
    func playSE(_ rawName: String, volume: Float = 1, loop: Bool = false, fadeIn: Float = 0, named: String? = nil, ui: Bool = false) {
        ensureVolumes()
        if backgroundPaused { return }
        resumeAfterInterruptionIfNeeded()
        if sessionInterrupted { return }
        let n = AudioEngine.normalizeCueName(rawName)
        if n.isEmpty { return }
        var found: (prefix: String, category: Category, url: URL)? = nil
        for (prefix, cat) in [("SE", Category.se), ("Voice", Category.voice), ("ME", Category.se), ("BGM", Category.se)] {
            let cue = prefix + "_" + n
            if let u = findAssetURL(cue) { found = (prefix, cat, u); break }
        }
        guard let f = found else {
            // The first lookup (SE/) is the canonical cue id logged for an absent asset.
            logMissing("SE_" + n)
            return
        }
        let cue = f.prefix + "_" + n
        guard let p = makePlayer(url: f.url, cue: cue) else { return }
        p.numberOfLoops = loop ? -1 : 0
        p.currentTime = 0
        let slot = Slot(player: p, cue: cue, category: f.category, gain: max(0, volume))
        slot.named = named
        slot.ui = ui
        if f.category == .voice && named == nil { currentVoice = slot }
        startSlot(slot, fadeIn: fadeIn)
    }

    /// DGDirector::Speak / Remark: /Game/Bacchus/Audio/Voice/<name> at Vol(Voice).
    func playVoice(_ rawName: String, volume: Float = 1, loop: Bool = false, stopPrevious: Bool = true) {
        ensureVolumes()
        if backgroundPaused { return }
        resumeAfterInterruptionIfNeeded()
        if sessionInterrupted { return }
        let n = AudioEngine.normalizeCueName(rawName)
        if n.isEmpty { return }
        if stopPrevious { stopVoice() }
        let cue = "Voice_" + n
        guard let url = findAssetURL(cue) else {
            logMissing(cue)
            return
        }
        guard let p = makePlayer(url: url, cue: cue) else { return }
        p.numberOfLoops = loop ? -1 : 0
        p.currentTime = 0
        let slot = Slot(player: p, cue: cue, category: .voice, gain: max(0, volume))
        currentVoice = slot
        startSlot(slot, fadeIn: 0)
    }

    /// Dialogue hook with DialogueNoVoice / NoVoice variants (DGScript.cpp:867-871, 898-903).
    /// `noVoice == true` or an empty key plays nothing at all.
    func dialogueVoice(_ key: String?, noVoice: Bool = false) {
        if noVoice { return }
        guard let k = key, !k.isEmpty else { return }
        playVoice(k)
    }

    /// DGScript.cpp:311-315 VoiceStop: fades the speaking voice over 0.1 s.
    func stopVoice(fade: Float = 0.1, includeNamed: Bool = false) {
        for s in slots where s.category == .voice {
            if !includeNamed && s.named != nil { continue }
            if s.isFading && s.stopWhenDone { continue }
            startFade(s, to: 0, duration: TimeInterval(max(0, fade)), stopWhenDone: true)
        }
        currentVoice = nil
    }

    /// Named PlaySE loops (e.g. "SoulLoop", "ExpGauge_Loop" ... stopped with their Stop cue).
    func stopNamed(_ name: String, fade: Float = 0.1) {
        for s in slots where s.named == name {
            if s.isFading && s.stopWhenDone { continue }
            startFade(s, to: 0, duration: TimeInterval(max(0, fade)), stopWhenDone: true)
        }
    }

    var isVoicePlaying: Bool {
        guard let v = currentVoice else { return false }
        return v.player.isPlaying || v.pausedByEngine
    }

    func isBGMPlaying(_ name: String? = nil) -> Bool {
        guard let b = bgmSlot else { return false }
        if let n = name, b.cue != "BGM_" + AudioEngine.normalizeCueName(n) { return false }
        return b.player.isPlaying || b.pausedByEngine
    }

    /// Immediate stop of everything (teardown/reset only; normal transitions use stopBGM).
    func stopAll() {
        fadeTimer?.invalidate()
        fadeTimer = nil
        let all = slots
        slots.removeAll()
        for s in all {
            s.player.stop()
            s.isFading = false
        }
        bgmSlot = nil
        currentVoice = nil
        bgmName = ""
        bgmStartedAt = 0
        baseTune = Tune()
        eventTune = Tune()
        eventOwner = 0
        level = 1
        levelOwner = 0
        pausedAt = 0
    }
}
