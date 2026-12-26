import UIKit
import AVFoundation

// MARK: - Platform suspend/resume participants (G14)

/// Views/controllers that own time-based state (timers, display links, AVPlayer, Metal loop)
/// and must hold it while the app is inactive, in the background or interrupted.
/// G14: `PlatformLifecycle` walks the active StageVC stage tree and calls these.
protocol DGPlatformSuspendable: AnyObject {
    func dgPlatformSuspend()
    func dgPlatformResume()
}

// MARK: - App lifecycle / audio session / memory (G14)

/// Platform integration for the port (iOS 16+, UIKit + AVFoundation only):
/// - `UIApplication` willResignActive / didEnterBackground / didBecomeActive / willTerminate:
///   pauses every `DGPlatformSuspendable` under the active stage and resumes on return.
/// - `AVAudioSession` category + activation, and `AVAudioSession.interruptionNotification`
///   (began -> suspend, ended -> resume).
/// - Suspend/terminate persistence hook calls the existing progress save (`progress_save()`)
///   only after the initial `progress_load()`; G06's SaveSystem can add full run snapshots via
///   `registerSuspendHook(id:)` / `registerResumeHook(id:)` without editing this file.
/// - Memory warning cache trim (`applicationDidReceiveMemoryWarning`).
///
/// Reference: the recovered UE C++ game has no app-level lifecycle code (UE handles background /
/// audio at engine level); the UX contract here is "game freezes while away and continues
/// exactly where it was", matching the original SetGamePaused freeze used by the pause menu.
final class PlatformLifecycle {
    static let shared = PlatformLifecycle()

    enum SuspendReason: Hashable {
        case inactive
        case background
        case interruption
    }

    private var observers: [NSObjectProtocol] = []
    private var reasons: Set<SuspendReason> = []
    private var started = false
    private var progressLoaded = false
    private(set) var suspended = false

    /// Audio session configuration. NOTE: the original UE audio-session category is engine-level
    /// and absent from the recovered C++ game code; `.playback` keeps the port's AVPlayer movie
    /// audio (and G01's BGM/SE/voice) audible with the ring/silent switch, as a console-style game
    /// does. G01 may adjust these before `start()` or call `configureAudioSession()` again.
    var audioCategory: AVAudioSession.Category = .playback
    var audioCategoryMode: AVAudioSession.Mode = .default
    var audioCategoryOptions: AVAudioSession.CategoryOptions = []
    private(set) var audioConfigured = false
    private(set) var audioActive = false
    /// AVAudioSessionInterruptionOptionKey.shouldResume from the last `.ended` interruption.
    private(set) var interruptionShouldResume = true

    /// App-level hooks for packages that own their own state (e.g. G06 SaveSystem on suspend).
    private(set) var suspendHooks: [String: () -> Void] = [:]
    private(set) var resumeHooks: [String: () -> Void] = [:]
    /// One-shot callbacks that came due while suspended (asyncAfter / Timer completions).
    private var deferred: [() -> Void] = []
    var hasDeferred: Bool { !deferred.isEmpty }

    private init() {}

    func registerSuspendHook(id: String, _ fn: @escaping () -> Void) { suspendHooks[id] = fn }
    func registerResumeHook(id: String, _ fn: @escaping () -> Void) { resumeHooks[id] = fn }

    /// Run `fn` now when the app is active, or queue it in order until resume when suspended.
    func whenResumed(_ fn: @escaping () -> Void) {
        if suspended { deferred.append(fn) } else { fn() }
    }

    /// Called by StageVC after `progress_load()` so lifecycle persistence never writes defaults
    /// over a stored profile before it has been read.
    func noteProgressLoaded() { progressLoaded = true }

    // MARK: start

    func start() {
        guard !started else { return }
        started = true
        configureAudioSession()
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.suspend(.inactive)
        })
        observers.append(nc.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            self?.didEnterBackground()
        })
        observers.append(nc.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { _ in
            dgLog("Platform: willEnterForeground\n")
        })
        observers.append(nc.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.didBecomeActive()
        })
        observers.append(nc.addObserver(forName: UIApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            self?.willTerminate()
        })
        observers.append(nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            self?.audioInterruption(note)
        })
        observers.append(nc.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { [weak self] _ in
            self?.handleMemoryWarning()
        })
        dgLog("Platform: lifecycle started os=\(ProcessInfo.processInfo.operatingSystemVersionString) category=\(audioCategory.rawValue)\n")
    }

    // MARK: app notifications

    private func didEnterBackground() {
        suspend(.background)
        persistProgress()
        deactivateAudioSession()
    }

    private func didBecomeActive() {
        resume(.inactive)
        resume(.background)
        if !suspended && !audioActive { activateAudioSession() }
    }

    private func willTerminate() {
        persistProgress()
        dgLog("Platform: willTerminate\n")
    }

    private func audioInterruption(_ note: Notification) {
        guard let info = note.userInfo,
              let raw = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        switch type {
        case .began:
            audioActive = false
            suspend(.interruption)
            dgLog("Platform: audio interruption began\n")
        case .ended:
            let optRaw = (info[AVAudioSessionInterruptionOptionKey] as? UInt) ?? 0
            let shouldResume = AVAudioSession.InterruptionOptions(rawValue: optRaw).contains(.shouldResume)
            interruptionShouldResume = shouldResume
            dgLog("Platform: audio interruption ended shouldResume=\(shouldResume ? 1 : 0)\n")
            // Always lift the interruption reason once iOS ends it; without .shouldResume iOS
            // will not let a non-mixable session reactivate, but the game must not stay frozen.
            resume(.interruption)
        @unknown default:
            break
        }
    }

    // MARK: suspend / resume (ref-counted by reason)

    func suspend(_ reason: SuspendReason) {
        reasons.insert(reason)
        guard !suspended else {
            dgLog("Platform: suspend reason=\(reason) already suspended reasons=\(reasons.count)\n")
            return
        }
        suspended = true
        StageVC.current?.dgPlatformSuspend()
        // Post-order: every participant snapshots its own pre-suspend state. BattleView runs last
        // and only marks its timers suspended (its child views froze themselves).
        let views = PlatformLifecycle.forEachSuspendable(in: StageVC.current?.stage, childrenFirst: true) { $0.dgPlatformSuspend() }
        for id in suspendHooks.keys.sorted() { suspendHooks[id]?() }
        dgLog("Platform: suspend reason=\(reason) views=\(views) reasons=\(reasons.count)\n")
    }

    func resume(_ reason: SuspendReason) {
        guard reasons.remove(reason) != nil else { return }
        guard reasons.isEmpty, suspended else {
            dgLog("Platform: resume reason=\(reason) still held reasons=\(reasons.count)\n")
            return
        }
        suspended = false
        // Honour shouldResume for interruption-only resumes; app/background resumes always reactivate.
        if reason != .interruption || interruptionShouldResume { activateAudioSession() }
        // Post-order: children restore their snapshots first, then BattleView re-asserts the
        // pause-menu state (and resumes anything held only by the platform pause).
        let views = PlatformLifecycle.forEachSuspendable(in: StageVC.current?.stage, childrenFirst: true) { $0.dgPlatformResume() }
        StageVC.current?.dgPlatformResume()
        for id in resumeHooks.keys.sorted() { resumeHooks[id]?() }
        let q = deferred
        deferred.removeAll()
        if !q.isEmpty { dgLog("Platform: resume running deferred callbacks=\(q.count)\n") }
        for fn in q { fn() }
        dgLog("Platform: resume after \(reason) views=\(views)\n")
    }

    @discardableResult
    private static func forEachSuspendable(in root: UIView?, childrenFirst: Bool, _ body: (DGPlatformSuspendable) -> Void) -> Int {
        guard let root = root else { return 0 }
        var n = 0
        if !childrenFirst, let s = root as? DGPlatformSuspendable { body(s); n += 1 }
        for v in root.subviews { n += forEachSuspendable(in: v, childrenFirst: childrenFirst, body) }
        if childrenFirst, let s = root as? DGPlatformSuspendable { body(s); n += 1 }
        return n
    }

    // MARK: audio session

    func configureAudioSession() {
        let s = AVAudioSession.sharedInstance()
        do {
            try s.setCategory(audioCategory, mode: audioCategoryMode, options: audioCategoryOptions)
            audioConfigured = true
        } catch {
            dgLog("Platform: AVAudioSession.setCategory failed: \(error)\n")
        }
        activateAudioSession()
    }

    func activateAudioSession() {
        guard audioConfigured else { return }
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            audioActive = true
        } catch {
            dgLog("Platform: AVAudioSession.setActive(true) failed: \(error)\n")
        }
    }

    func deactivateAudioSession() {
        guard audioActive else { return }
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            audioActive = false
        } catch {
            dgLog("Platform: AVAudioSession.setActive(false) failed: \(error)\n")
        }
    }

    // MARK: persistence / memory

    /// Persist already-synced progress (Rules.swift:517 `progress_save`). Never changes progress
    /// state (unlike save_run(), which snapshots a new run), so a first-launch title screen keeps
    /// `bStarted == false`. G06 SaveSystem should use `registerSuspendHook(id:)` for run snapshots.
    private func persistProgress() {
        guard progressLoaded, StageVC.current != nil else { return }
        progress_save()
        dgLog("Platform: progress_save on lifecycle\n")
    }

    /// UIApplication.didReceiveMemoryWarningNotification -> drop re-loadable caches.
    func handleMemoryWarning() {
        Res.shared.trimCaches()
        URLCache.shared.removeAllCachedResponses()
        dgLog("Platform: memory warning (caches trimmed)\n")
    }
}
