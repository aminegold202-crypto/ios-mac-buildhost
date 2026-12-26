import UIKit

// MARK: - G05: endings (DGScript.cpp:769 AchieveEnding, 916-933 ShowEnding/HideEnding)
//
// The original renders WB_Ending as a UDGUI::Overlay (z 58) on top of the event scene
// (DGScript.cpp:919). ShowEnding:
//   * Layout=Full toggles FullPictureScaleBox / FullVoiceBand / FullVoiceText / FullNameBand on and
//     PictureSizeBox off; otherwise the reverse (DGScript.cpp:920).
//   * image brush <- T_ENDING_xxx, ImageSize = texture size; Full layout applies RenderTransform
//     scale Zoom around pivot (FocusX, FocusY) (DGScript.cpp:921).
//   * FullVoiceText / NameText / HeadingTextBlock / HeadingSerifTextBlock <- Voice / Name / Heading;
//     the HeadingSerifTextBlock (voice line under the frame) is hidden in Full layout (DGScript.cpp:922).
//   * root fades in 0..1 over FadeSeconds (min .01), then PlaySE(voice key) and wait for Next
//     (>1 s after the fade), auto mode (>1 s) or 600 s (DGScript.cpp:923-925).
// HideEnding fades picture + words + HeadingRoot out over FadeSeconds (min .01), keeps black/frame
// for KeepBackSeconds, then drops the overlay (DGScript.cpp:927-933).
//
// G04 (event-script runtime) can call EndingDirector.shared.achieveEnding / showEnding(id:) /
// hideEnding / playStaffRoll exactly where it executes the matching script commands. Until then the
// game-over path (CS_Battle_GameOver, MatchUI.swift) drives ending 1 through presentGameOverEnding.

struct EndingSpec {
    let id: Int
    let imageAsset: String
    let headingKey: String
    let voiceKey: String
    let nameKey: String
    let fadeSeconds: CGFloat
    let fullLayout: Bool
    let zoom: CGFloat
    let focusX: CGFloat
    let focusY: CGFloat
    let table: String
    /// Script that executes AchieveEnding/ShowEnding for this ending (Resources/data/Scripts.json).
    let triggerScript: String
    let achieveIndex: Int
    let showIndex: Int

    init(id: Int, imageAsset: String, headingKey: String, voiceKey: String, nameKey: String,
         fadeSeconds: CGFloat = 0.3, fullLayout: Bool = false,
         zoom: CGFloat = 1, focusX: CGFloat = 0.5, focusY: CGFloat = 0.5,
         table: String = "EndingCall", triggerScript: String, achieveIndex: Int, showIndex: Int) {
        self.id = id
        self.imageAsset = imageAsset
        self.headingKey = headingKey
        self.voiceKey = voiceKey
        self.nameKey = nameKey
        self.fadeSeconds = fadeSeconds
        self.fullLayout = fullLayout
        self.zoom = zoom
        self.focusX = focusX
        self.focusY = focusY
        self.table = table
        self.triggerScript = triggerScript
        self.achieveIndex = achieveIndex
        self.showIndex = showIndex
    }
}

/// Ending trigger matrix extracted from Resources/data/Scripts.json. Every entry lists the exact
/// AchieveEnding / ShowEnding row in the script; the image / text keys and options match the
/// ShowEnding command's arguments (see G05_ENDINGS_CREDITS.md for the caller matrix).
enum EndingCatalog {
    static let all: [EndingSpec] = [
        EndingSpec(id: 1, imageAsset: "T_ENDING_000", headingKey: "END_HEADING_BAD", voiceKey: "END_000_VOICE", nameKey: "END_000",
                   triggerScript: "CS_Battle_GameOver", achieveIndex: 0, showIndex: 1),
        EndingSpec(id: 2, imageAsset: "T_ENDING_010", headingKey: "END_HEADING_BAD", voiceKey: "END_010_VOICE", nameKey: "END_010",
                   triggerScript: "CS_EVENT_100_00", achieveIndex: 15, showIndex: 16),
        EndingSpec(id: 3, imageAsset: "T_ENDING_020", headingKey: "END_HEADING_TRUE_Q", voiceKey: "END_020_VOICE", nameKey: "END_020",
                   triggerScript: "CS_EVENT_END02_00", achieveIndex: 98, showIndex: 99),
        EndingSpec(id: 4, imageAsset: "T_ENDING_030", headingKey: "END_HEADING_BAD", voiceKey: "END_030_VOICE", nameKey: "END_030",
                   triggerScript: "CS_EVENT_END03_00", achieveIndex: 41, showIndex: 42),
        EndingSpec(id: 5, imageAsset: "T_ENDING_040", headingKey: "END_HEADING_BAD", voiceKey: "END_040_VOICE", nameKey: "END_040",
                   fadeSeconds: 0.0, triggerScript: "CS_EVENT_END05_00", achieveIndex: 14, showIndex: 15),
        EndingSpec(id: 6, imageAsset: "T_ENDING_050", headingKey: "END_HEADING_BAD", voiceKey: "END_050_VOICE", nameKey: "END_050",
                   triggerScript: "CS_EVENT_END06_00", achieveIndex: 28, showIndex: 29),
        EndingSpec(id: 7, imageAsset: "T_ENDING_060", headingKey: "END_HEADING_BAD", voiceKey: "END_060_VOICE", nameKey: "END_060",
                   triggerScript: "CS_EVENT_END07_01", achieveIndex: 48, showIndex: 49),
        EndingSpec(id: 8, imageAsset: "T_ENDING_070", headingKey: "END_HEADING_BAD", voiceKey: "END_070_VOICE", nameKey: "END_070",
                   triggerScript: "CS_EVENT_END08_00", achieveIndex: 46, showIndex: 47),
        EndingSpec(id: 9, imageAsset: "T_ENDING_080", headingKey: "END_HEADING_TRUE", voiceKey: "END_080_VOICE", nameKey: "END_080",
                   triggerScript: "CS_EVENT_END09_00", achieveIndex: 50, showIndex: 51),
        EndingSpec(id: 10, imageAsset: "T_ENDING_090", headingKey: "END_HEADING_HAPPY", voiceKey: "END_090_VOICE", nameKey: "END_090",
                   fullLayout: true, zoom: 1.55, focusX: 0.458, focusY: 0.425,
                   triggerScript: "CS_EVENT_END10_00", achieveIndex: 60, showIndex: 61),
        EndingSpec(id: 11, imageAsset: "T_ENDING_100", headingKey: "END_HEADING_HAPPY", voiceKey: "END_100_VOICE", nameKey: "END_100",
                   fadeSeconds: 0.0, fullLayout: true,
                   triggerScript: "CS_EVENT_CHALLENGE_100_00", achieveIndex: 26, showIndex: 27),
    ]

    static func spec(id: Int) -> EndingSpec? { all.first { $0.id == id } }

    /// Resolve by the ShowEnding `Image` argument (e.g. "T_ENDING_000") for a script runtime (G04).
    static func spec(imageAsset: String) -> EndingSpec? {
        let name = Res.assetName(imageAsset)
        return all.first { $0.imageAsset == name }
    }
}

// MARK: - Ending unlock / gallery persistence
//
// Unlocked endings are persisted by progressionAchieveEnding (DGScript.cpp:769): G.endings bits,
// dgProgress.endings in UserDefaults "dg.progress.v12" and challengeUnlocked for ID >= 10.
// The gallery "viewed" flags (an ending picture that has actually been shown) live beside it in
// the same UserDefaults domain under "dg.endings.viewed.v12"; DG_NOPERSIST / DG_RESET_PROGRESS
// (the app's existing test hooks) are honoured and progress_clear() removes the key as well.
enum EndingGalleryStore {
    static let viewedKey = "dg.endings.viewed.v12"

    static func unlockedIDs() -> [Int] { Array(Set(dgProgress.endings)).sorted() }

    static func viewedIDs() -> [Int] {
        if ProcessInfo.processInfo.environment["DG_RESET_PROGRESS"] != nil { return [] }
        guard let arr = UserDefaults.standard.array(forKey: viewedKey) as? [Int] else { return [] }
        return Array(Set(arr)).sorted()
    }

    static func isUnlocked(_ id: Int) -> Bool { dgProgress.endings.contains(id) }

    static func isViewed(_ id: Int) -> Bool { viewedIDs().contains(id) }

    static func markViewed(_ id: Int) {
        let env = ProcessInfo.processInfo.environment
        if env["DG_NOPERSIST"] != nil || env["DG_RESET_PROGRESS"] != nil { return }
        var ids = viewedIDs()
        if !ids.contains(id) {
            ids.append(id)
            ids.sort()
            UserDefaults.standard.set(ids, forKey: viewedKey)
        }
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: viewedKey)
    }
}

// MARK: - WB_Ending overlay

/// CS_Battle_GameOver:2-5 continuation driven after ShowEnding's Next (DGScript.cpp:882, 864, 881):
///   FadeIn [0.5] (blocks .5 s; skipped visually because WB_Ending's black BK is opaque)
///   SetBGMVolume [0.3, 0.3] (onHoldStart)
///   Wait [2.0]  -> hold duration .5 + 2.0 s, taps ignored
///   WaitNext [] -> tap accepted at once, or auto-advance .3 s after the hold (onDone).
struct EndingHoldNext {
    let duration: CGFloat
    let autoDelay: CGFloat
    let onHoldStart: (() -> Void)?
    let onDone: () -> Void
}

final class EndingOverlay {
    private enum Phase { case fadeIn, waiting, holding, holdTap, hiding, keeping, done }

    let spec: EndingSpec
    let tree: WBTreeView
    let autoMode: Bool
    var onNext: (() -> Void)?
    let holdNext: EndingHoldNext?
    /// G04 hook: taps on the overlay after ShowEnding's first Next when no `holdNext` driver is
    /// attached (the script runtime's own WaitNext / hold continuation listens here).
    var onTapAfterNext: (() -> Void)?

    private var phase: Phase = .fadeIn
    private var elapsed: CGFloat = 0
    private var fadeD: CGFloat = 0.3
    private var hideD: CGFloat = 0.3
    private var hideKeep: CGFloat = 0
    private var nextRequested = false
    private var nextFired = false
    private var holdFired = false
    private var hideCompletion: (() -> Void)?
    private(set) var finished = false

    /// Names faded by HideEnding (DGScript.cpp:930); black BK and the CommonFrame frame stay.
    private static let hideNodes = ["PictureSizeBox", "FullPictureScaleBox", "FullVoiceBand",
                                    "FullVoiceText", "FullNameBand", "NameText"]

    init(spec: EndingSpec, tree: WBTreeView, autoMode: Bool, onNext: (() -> Void)?, holdNext: EndingHoldNext? = nil) {
        self.spec = spec
        self.tree = tree
        self.autoMode = autoMode
        self.onNext = onNext
        self.holdNext = holdNext
        self.fadeD = max(0.01, spec.fadeSeconds)
        self.elapsed = 0
        tree.setOpacity("RootCanvas", 0)
    }

    func requestNext() {
        // DGScript.cpp:358 only sets bNext while bWantNext is true (ShowEnding after the fade, or
        // WaitNext during the hold continuation). Taps during the fade-in or the Wait are ignored.
        guard phase == .waiting || phase == .holdTap else { return }
        nextRequested = true
    }

    /// Background tap routing: before the first Next it feeds ShowEnding's bNext (DGScript.cpp:925);
    /// after that a script-driven continuation (no `holdNext`) receives the taps through
    /// `onTapAfterNext` so G04 can run the following WaitNext (DGScript.cpp:881).
    func handleBackgroundTap() {
        if nextFired && holdNext == nil { onTapAfterNext?(); return }
        requestNext()
    }

    func beginHide(fadeSeconds: CGFloat, keepBackSeconds: CGFloat, completion: (() -> Void)?) {
        guard !finished else { completion?(); return }
        hideCompletion = completion
        hideD = max(0.01, fadeSeconds)
        hideKeep = max(0, keepBackSeconds)
        phase = .hiding
        elapsed = 0
        // The overlay still covers the stage while it fades (the original drops it only after
        // KeepBackSeconds): keep eating taps so nothing underneath reacts during HideEnding.
        tree.onBackgroundTap = {}
    }

    private func setHideAlpha(_ a: CGFloat) {
        for n in EndingOverlay.hideNodes { tree.setOpacity(n, a) }
        tree.setOpacity("HeadingRoot", a)
    }

    private func fireNext() {
        guard !nextFired else { return }
        nextFired = true
        // DGScript.cpp:925 ends ShowEnding's wait with Hush() -> VoiceStop() (DGScript.cpp:310-313).
        AudioEngine.shared.stopVoice()
        if let hold = holdNext {
            // CS_Battle_GameOver:2-4: FadeIn .5 (waited) + SetBGMVolume + Wait 2.0.
            phase = .holding
            elapsed = 0
            nextRequested = false
            hold.onHoldStart?()
            return
        }
        let cb = onNext
        onNext = nil
        cb?()
    }

    private func fireHoldNext() {
        guard !holdFired else { return }
        holdFired = true
        holdNext?.onDone()
    }

    private func finishHide() {
        guard !finished else { return }
        finished = true
        phase = .done
        tree.removeFromSuperview()
        let cb = hideCompletion
        hideCompletion = nil
        cb?()
    }

    func tick(_ dt: CGFloat) {
        switch phase {
        case .fadeIn:
            elapsed += dt
            let a = min(1, elapsed / fadeD)
            tree.setOpacity("RootCanvas", a)
            if elapsed >= fadeD {
                tree.setOpacity("RootCanvas", 1)
                // DGScript.cpp:924 PlaySE(VK): the key is not an audio cue in the shipped assets, so
                // playSE logs SE_<key> as missing and returns (kept for parity).
                AudioEngine.shared.playSE(spec.voiceKey)
                phase = .waiting
                elapsed = 0
            }
        case .waiting:
            elapsed += dt
            // DGScript.cpp:925 (bNext && >1 s) || (bAuto && >1 s) || >600 s
            if (nextRequested && elapsed > 1) || (autoMode && elapsed > 1) || elapsed > 600 {
                fireNext()
            }
        case .holding:
            // CS_Battle_GameOver:2-4 FadeIn [0.5] (waited) + SetBGMVolume [0.3, 0.3] + Wait [2.0].
            elapsed += dt
            if let hold = holdNext, elapsed >= hold.duration {
                phase = .holdTap
                elapsed = 0
                nextRequested = false
            }
        case .holdTap:
            // DGScript.cpp:881 WaitNext: bNext || (bAuto && > .3 s); no 600 s timeout in the original.
            elapsed += dt
            if nextRequested || (autoMode && elapsed > (holdNext?.autoDelay ?? 0.3)) {
                fireHoldNext()
            }
        case .hiding:
            elapsed += dt
            let a = max(0, 1 - elapsed / hideD)
            setHideAlpha(a)
            if elapsed >= hideD {
                setHideAlpha(0)
                if hideKeep > 0 {
                    phase = .keeping
                    elapsed = 0
                } else {
                    finishHide()
                }
            }
        case .keeping:
            elapsed += dt
            if elapsed >= hideKeep { finishHide() }
        case .done:
            break
        }
    }
}

// MARK: - EndingDirector (script-command surface for G04)

final class EndingDirector {
    static let shared = EndingDirector()
    private(set) var overlay: EndingOverlay?

    private init() {}

    /// DGScript.cpp:769 AchieveEnding(N): bits, dgProgress.endings, challenge unlock for N >= 10, Sync, Save.
    @discardableResult
    func achieveEnding(_ id: Int) -> Bool {
        progressionAchieveEnding(id)
        dgLog("Ending: achieve \(id) endings=\(dgProgress.endings) challenge=\(dgProgress.challengeUnlocked)\n")
        return true
    }

    /// DGScript.cpp:916 ShowEnding. Returns nil when WB_Ending / the stage is unavailable.
    /// When `holdNext` is set the overlay runs the CS_Battle_GameOver:2-5 hold continuation instead of
    /// calling `onNext` at the first Next.
    @discardableResult
    func showEnding(_ spec: EndingSpec, autoMode: Bool = false, onNext: (() -> Void)? = nil,
                    holdNext: EndingHoldNext? = nil) -> EndingOverlay? {
        guard let stage = StageVC.current?.stage else { return nil }
        // DGScript.cpp:919 Drop(Ending) happens before the new overlay is built.
        cancelCurrent()
        guard let def = WBStore.shared.screen("WB_Ending") else {
            dgLog("Ending: WB_Ending layout missing\n")
            return nil
        }
        let tree = WBTreeView(screen: def)
        tree.frame = stage.bounds

        let full = spec.fullLayout
        // DGScript.cpp:920
        tree.show("PictureSizeBox", !full)
        tree.show("FullPictureScaleBox", full)
        tree.show("FullVoiceBand", full)
        tree.show("FullVoiceText", full)
        tree.show("FullNameBand", full)
        // NameText is a sibling of FullNameBand and is never toggled by ShowEnding: it stays visible
        // in both layouts (DGScript.cpp:920-922 only sets its text).

        // DGScript.cpp:921 picture brush on FullPictureImage / PictureImage
        let imageName = full ? "FullPictureImage" : "PictureImage"
        applyEndingImage(tree, name: imageName, asset: spec.imageAsset)
        if full {
            // RenderScale(Zoom) around RenderTransformPivot(FocusX, FocusY)
            tree.setProp("FullPictureImage", "RenderTransformPivot", [spec.focusX, spec.focusY])
            tree.setProp("FullPictureImage", "RenderTransform", ["Scale": [spec.zoom, spec.zoom]])
        }

        // DGScript.cpp:922 texts (DA_LocalizeTextData_EndingCall)
        let heading = TextDB.shared.text(table: spec.table, key: spec.headingKey)
        let voice = TextDB.shared.text(table: spec.table, key: spec.voiceKey)
        let name = TextDB.shared.text(table: spec.table, key: spec.nameKey)
        tree.setText("FullVoiceText", voice)
        tree.setText("NameText", name)
        tree.show("HeadingRoot", true)
        tree.setText("HeadingTextBlock", heading)
        tree.setText("HeadingSerifTextBlock", voice)
        tree.show("HeadingSerifTextBlock", !full)

        let ov = EndingOverlay(spec: spec, tree: tree, autoMode: autoMode, onNext: onNext, holdNext: holdNext)
        tree.onBackgroundTap = { [weak ov] in ov?.handleBackgroundTap() }
        tree.tickHandlers.append { [weak self] dt in self?.tick(dt) }
        stage.addSubview(tree)
        tree.relayout()
        overlay = ov
        EndingGalleryStore.markViewed(spec.id)
        dgLog("Ending: show id=\(spec.id) full=\(full) image=\(spec.imageAsset)\n")
        return ov
    }

    /// Convenience for script callers holding only the AchieveEnding ID (1...11).
    @discardableResult
    func showEnding(id: Int, autoMode: Bool = false, onNext: (() -> Void)? = nil,
                    holdNext: EndingHoldNext? = nil) -> EndingOverlay? {
        guard let spec = EndingCatalog.spec(id: id) else {
            dgLog("Ending: no catalog entry for id \(id)\n")
            return nil
        }
        return showEnding(spec, autoMode: autoMode, onNext: onNext, holdNext: holdNext)
    }

    /// DGScript.cpp:927 HideEnding.
    func hideEnding(fadeSeconds: CGFloat = 0.3, keepBackSeconds: CGFloat = 0, completion: (() -> Void)? = nil) {
        guard let ov = overlay, !ov.finished else { completion?(); return }
        ov.beginHide(fadeSeconds: fadeSeconds, keepBackSeconds: keepBackSeconds, completion: completion)
    }

    /// DGScript.cpp:964 PlayStaffRoll (assets in Resources/data/Game/EventScript/StaffRoll).
    @discardableResult
    func playStaffRoll(asset: String, fadeSeconds: CGFloat = 0.5, wait: Bool = true,
                       autoMode: Bool = false, completion: (() -> Void)? = nil) -> Bool {
        guard let stage = StageVC.current?.stage else { completion?(); return false }
        return CreditsController.shared.presentStaffRoll(on: stage, asset: asset,
                                                         fadeSeconds: fadeSeconds, wait: wait,
                                                         autoMode: autoMode, onFinish: completion)
    }

    /// CS_Battle_GameOver driven by the port's game-over path (MatchUI.swift): AchieveEnding(1) is done
    /// by the caller, then ShowEnding(T_ENDING_000 ...) (idx 1) -> Next -> hold continuation
    /// FadeIn [0.5] + SetBGMVolume [0.3, 0.3] (idx 2-3) + Wait [2.0] (idx 4) -> WaitNext (idx 5) ->
    /// HideEnding(FadeSeconds .3, KeepBackSeconds .2) (idx 6) -> Growth("", false, true).
    /// Returns false when the overlay cannot be shown so the caller can continue to Growth immediately.
    @discardableResult
    func presentGameOverEnding(onDone: @escaping () -> Void) -> Bool {
        guard let spec = EndingCatalog.spec(id: 1) else { return false }
        let hold = EndingHoldNext(
            duration: 2.5,          // CS_Battle_GameOver:2 FadeIn [0.5] (script-waited) + :4 Wait [2.0]
            autoDelay: 0.3,         // :5 WaitNext auto delay (bAuto)
            onHoldStart: { AudioEngine.shared.musicLevel(0.3, duration: 0.3) },   // :3 SetBGMVolume [0.3, 0.3]
            onDone: { [weak self] in
                guard let self = self else { onDone(); return }
                self.hideEnding(fadeSeconds: 0.3, keepBackSeconds: 0.2, completion: onDone)
            })
        let ov = showEnding(spec, autoMode: dgFast, holdNext: hold)
        return ov != nil
    }

    /// Remove the overlay and any pending hide callback (Flow.clearStage / stage reset).
    func reset() {
        teardown()
    }

    /// Drop the active overlay without calling hide completions (C++ Drop(Ending)).
    func cancelCurrent() {
        teardown()
    }

    private func teardown() {
        overlay?.tree.removeFromSuperview()
        overlay = nil
    }

    private func tick(_ dt: CGFloat) {
        guard let ov = overlay else { return }
        ov.tick(dt)
        // The hide completion can resume the script and re-enter showEnding synchronously; only
        // clear the finished overlay that is still the current one.
        if overlay === ov && ov.finished { overlay = nil }
    }

    private func applyEndingImage(_ tree: WBTreeView, name: String, asset: String) {
        guard let v = tree.find(name) else { return }
        // DGScript.cpp:921 `if (T) { ... }`: without the texture the authored brush is left untouched
        // (FullPictureImage has no brush at all, PictureImage keeps its declared 2560x1452 brush).
        guard let img = Res.shared.image(asset: asset) else { return }
        var brush = asDict(v.node.props["Brush"]) ?? [:]
        brush["ResourceObject"] = asset
        brush["ImageSize"] = [img.size.width, img.size.height]
        brush["DrawAs"] = 3   // ESlateBrushDrawType::Image
        v.node.props["Brush"] = brush
        v.setNeedsDisplay()
    }
}
