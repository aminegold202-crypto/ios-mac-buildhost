import Foundation
import UIKit
import simd

// MARK: - EventScene (G04 data-driven script host)

/// Scene host for `Scripts.json` (`DGScript.cpp`: `DoNow` 726-858, `Do` 861-1000).
///
/// `ScriptRuntime` owns control flow (`goto`/`unless`/`pick`, `RunScript`, `Wait`, `WaitScriptTime`).
/// This view executes every other `do` opcode: dialogue, choices, comic images, fades, movies,
/// audio, ending cards (`WB_Ending`), item/tutorial/growth panels and state ops (`AchieveEnding`,
/// retry selection). Opcodes that only make sense on the 3D search/bar stage are acknowledged
/// (`ack`) and logged with `DG_EVENT_TRACE`; anything not handled here returns `false` so the
/// runtime logs `DGRuntime: unsupported opcode <op> at <script>#<pc>` and continues (no silent skip).
final class EventScene: UIView, ScriptHost, DGRemoteTouchable {
    let rt = ScriptRuntime()
    private(set) var scriptName = ""
    private(set) var eventId = ""
    /// Endings achieved by `AchieveEnding` in this run (G05/G06 can read after `onEventFinished`).
    private(set) var endingAchieved: [Int] = []
    /// `RetryFrom` (`DGDirector` enum): 1 last battle, 2 search, 3 previous search, 0 none.
    private(set) var retryFrom: Int = 0

    /// Clean completion hook for G05/G06: called with `eventId` once the root script finishes.
    var onEventFinished: ((String) -> Void)?
    /// Growth / level-up screens are visualised by the caller (MatchUI.growth) when installed.
    var onShowGrowth: ((_ retryText: String, _ leftOnly: Bool) -> Void)?
    /// `EnablePlayerControl` / `DisablePlayerControl` forwarding.
    var onPlayerControl: ((Bool) -> Void)?

    private static var ownerCounter: UInt = 0
    private let owner: UInt
    private var gen = 0
    private var finishedOnce = false

    private let comicImage = UIImageView()
    private let comicBlack = UIView()
    private let screenDark = UIView()
    private let whiteLayer = UIView()
    private let fadeLayer = UIView()
    private let noiseView = UIView()
    private let glowHost = UIView()
    private let overlayHost = UIView()
    private let movieHolder = UIView()
    private let dialogue = StoryText(frame: CGRect(x: 240, y: 800, width: 1440, height: 200))
    private let catcher = TouchCatcher(frame: .zero)

    private var choiceView: UIView?
    private var panelView: UIView?
    private var endingTree: WBTreeView?
    private var confirmTree: WBTreeView?
    private var staffView: TouchCatcher?
    private var movieView: MovieView?
    private var flipView: FrameMovieView?
    private var screenImages: [String: UIImageView] = [:]
    private var overlayViews: [String: UIImageView] = [:]
    private var glowViews: [UIImageView] = []

    private var inDialogue = false
    private var dialogueDone: (() -> Void)?
    private var dialogueAuto = false
    private var autoTimer: Timer?
    private var waitNextDone: (() -> Void)?
    private var panelDone: (() -> Void)?
    private var staffDone: (() -> Void)?
    private var staffTimer: Timer?
    private var comicOffset = CGPoint.zero
    private var comicScale: CGFloat = 1

    private var autoPlay: Bool {
        rt.skip || ProcessInfo.processInfo.environment["DG_EVENT_AUTO"] != nil
    }
    private var traceEnabled: Bool {
        ProcessInfo.processInfo.environment["DG_EVENT_TRACE"] != nil
    }

    // MARK: lifecycle

    override init(frame: CGRect) {
        EventScene.ownerCounter += 1
        self.owner = EventScene.ownerCounter
        super.init(frame: frame)
        buildLayers()
    }

    required init?(coder: NSCoder) { fatalError("EventScene is code-only") }

    private func buildLayers() {
        backgroundColor = .black
        clipsToBounds = true
        comicImage.frame = bounds
        comicImage.contentMode = .scaleAspectFit
        comicImage.backgroundColor = .black
        comicImage.isHidden = true
        addSubview(comicImage)
        for v in [glowHost, overlayHost, noiseView, screenDark, comicBlack, movieHolder, whiteLayer] {
            v.frame = bounds
            v.backgroundColor = .clear
            v.isUserInteractionEnabled = false
            addSubview(v)
        }
        noiseView.backgroundColor = UIColor(white: 0.45, alpha: 0.16)
        noiseView.isHidden = true
        screenDark.backgroundColor = UIColor(white: 0, alpha: 0.35)
        screenDark.isHidden = true
        comicBlack.backgroundColor = .black
        comicBlack.alpha = 0
        comicBlack.isHidden = true
        whiteLayer.backgroundColor = .white
        whiteLayer.alpha = 0
        whiteLayer.isHidden = true

        dialogue.frame = CGRect(x: 240, y: 800, width: 1440, height: 200)
        dialogue.fontSize = 38
        dialogue.fontPath = "Font_Main"
        dialogue.vCenter = true
        addSubview(dialogue)

        catcher.frame = bounds
        catcher.backgroundColor = .clear
        catcher.onTap = { [weak self] p in self?.stageTapped(p) }
        addSubview(catcher)

        fadeLayer.frame = bounds
        fadeLayer.backgroundColor = .black
        fadeLayer.alpha = 0
        fadeLayer.isHidden = true
        fadeLayer.isUserInteractionEnabled = false
        addSubview(fadeLayer)
    }

    /// Starts `script` (cancels any previous run). Returns false only when the script is missing.
    /// `flags` carries host scene state referenced by `Value` (`bOverkill`, `bSealed`, `SearchResumed`, `RabbitHasMemo`).
    @discardableResult
    func run(script: String, eventId: String? = nil, args: [String: Double] = [:], flags: [String: Double] = [:]) -> Bool {
        resetPresentation()
        finishedOnce = false
        scriptName = script
        self.eventId = eventId ?? script
        endingAchieved.removeAll()
        retryFrom = 0
        rt.host = self
        rt.autoMode = ProcessInfo.processInfo.environment["DG_AUTO"] != nil
        rt.flags = ["bOverkill": 0, "bSealed": 0, "SearchResumed": 0, "RabbitHasMemo": 0]
        for (k, v) in flags { rt.flags[k] = v }
        rt.onFinish = { [weak self] name in self?.scriptDone(name) }
        return rt.start(script: script, eventId: self.eventId, args: args)
    }

    /// Cancels the run and removes the scene (called by `StageVC.clearStage`).
    func cancel() {
        gen += 1
        rt.onFinish = nil
        rt.stop()
        resetPresentation()
        AudioEngine.shared.scriptEnds(owner)
        AudioEngine.shared.stopVoice(fade: 0.05)
        removeFromSuperview()
    }

    private func resetPresentation() {
        gen += 1
        autoTimer?.invalidate(); autoTimer = nil
        staffTimer?.invalidate(); staffTimer = nil
        inDialogue = false
        dialogueDone = nil
        dialogueAuto = false
        waitNextDone = nil
        panelDone = nil
        staffDone = nil
        dialogue.stop()
        dialogue.lines = []
        dialogue.setNeedsDisplay()
        choiceView?.removeFromSuperview(); choiceView = nil
        panelView?.removeFromSuperview(); panelView = nil
        endingTree?.removeFromSuperview(); endingTree = nil
        confirmTree?.removeFromSuperview(); confirmTree = nil
        staffView?.removeFromSuperview(); staffView = nil
        movieView?.pause(); movieView?.removeFromSuperview(); movieView = nil
        flipView?.stop(); flipView?.removeFromSuperview(); flipView = nil
        screenImages.values.forEach { $0.removeFromSuperview() }; screenImages.removeAll()
        overlayViews.values.forEach { $0.removeFromSuperview() }; overlayViews.removeAll()
        glowViews.forEach { $0.removeFromSuperview() }; glowViews.removeAll()
        glowHost.subviews.forEach { $0.removeFromSuperview() }
        overlayHost.subviews.forEach { $0.removeFromSuperview() }
        movieHolder.subviews.forEach { $0.removeFromSuperview() }
        comicImage.image = nil
        comicImage.transform = .identity
        comicImage.isHidden = true
        comicBlack.isHidden = true
        comicBlack.alpha = 0
        screenDark.isHidden = true
        noiseView.isHidden = true
        whiteLayer.isHidden = true
        whiteLayer.alpha = 0
        fadeLayer.isHidden = true
        fadeLayer.alpha = 0
        comicOffset = .zero
        comicScale = 1
        dialogue.frame = CGRect(x: 240, y: 800, width: 1440, height: 200)
    }

    private func scriptDone(_ name: String) {
        guard !finishedOnce else { return }
        finishedOnce = true
        let id = eventId
        dgLog("EventScene: finished \(name) event=\(id)\n")
        // DGScript.cpp:179 FEnd: a root Run calls UDGUI::ScriptEnds(runId) when it returns (also broken off).
        AudioEngine.shared.scriptEnds(owner)
        resetPresentation()
        onEventFinished?(id)
    }

    // MARK: ScriptHost

    func rtLog(_ message: String) {
        dgLog("\(message)\n")
    }

    func rtFinished(_ script: String, rt: ScriptRuntime) {
        AudioEngine.shared.scriptEnds(owner)
        AudioEngine.shared.stopVoice(fade: 0.05)
    }

    private func ack(_ op: String) {
        if traceEnabled { dgLog("EventScene: ack \(op) in \(scriptName)\n") }
    }

    /// Waits `seconds` on the main queue; skipped in `DG_INSTANT` / `DG_EVENT_AUTO`.
    private func waitSeconds(_ seconds: Double, done: @escaping () -> Void) {
        if dgFast || autoPlay || seconds <= 0 { done(); return }
        let g = gen
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            guard let self = self, self.gen == g else { return }
            done()
        }
    }

    private func animateLayer(_ layer: UIView, to alpha: CGFloat, duration: Double, wait: Bool, hideAtZero: Bool, done: @escaping () -> Void) {
        let d = dgFast ? 0.01 : max(0, duration)
        let finish: () -> Void = {
            if hideAtZero && alpha <= 0 { layer.isHidden = true }
            done()
        }
        if d <= 0 || !wait {
            if d <= 0 {
                layer.alpha = alpha
                finish()
            } else {
                UIView.animate(withDuration: d, animations: { layer.alpha = alpha }, completion: { _ in
                    if hideAtZero && alpha <= 0 { layer.isHidden = true }
                })
                done()
            }
            return
        }
        UIView.animate(withDuration: d, animations: { layer.alpha = alpha }, completion: { _ in finish() })
    }

    // MARK: dialogue and choices

    private func startDialogue(_ cmd: ScriptCmd, noVoice: Bool, done: @escaping () -> Void) {
        let (text, key) = cmd.t(0, "Text")
        if text.isEmpty {
            dialogue.stop()
            dialogue.lines = []
            dialogue.setNeedsDisplay()
            AudioEngine.shared.stopVoice(fade: 0.05)
            done()
            return
        }
        let hasSpeed = cmd.has(-1, "TextSpeed")
        let spd = cmd.f(-1, "TextSpeed", 22)
        let auto = cmd.b(-1, "Auto", false)
        let instant = dgFast || (hasSpeed && spd <= 0)
        playDialogue(text: text, key: key, noVoice: noVoice, auto: auto, instant: instant, cps: hasSpeed && spd > 0 ? CGFloat(spd) : 22, done: done)
    }

    private func playDialogue(text: String, key: String?, noVoice: Bool, auto: Bool, instant: Bool, cps: CGFloat, done: @escaping () -> Void) {
        autoTimer?.invalidate(); autoTimer = nil
        dialogueDone = done
        dialogueAuto = auto
        inDialogue = true
        dialogue.lines = storySplit(text)
        dialogue.fontSize = 38
        dialogue.instant = instant
        dialogue.startTyping(cps: cps) { [weak self] in
            guard let self = self, self.inDialogue, self.dialogueAuto else { return }
            self.scheduleAuto()
        }
        AudioEngine.shared.dialogueVoice(key, noVoice: noVoice)
    }

    private func scheduleAuto() {
        autoTimer?.invalidate()
        let delay: Double = (dgFast || autoPlay) ? 0.05 : 1.3
        let t = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            self?.advanceDialogue()
        }
        autoTimer = t
        RunLoop.main.add(t, forMode: .common)
    }

    private func advanceDialogue() {
        guard inDialogue else { return }
        inDialogue = false
        autoTimer?.invalidate(); autoTimer = nil
        let d = dialogueDone
        dialogueDone = nil
        AudioEngine.shared.stopVoice(fade: 0.05)
        d?()
    }

    private func showChoice(_ items: [String], help: [String], done: @escaping () -> Void) {
        choiceView?.removeFromSuperview()
        guard !items.isEmpty else { rt.result = 1; done(); return }
        let host = UIView(frame: bounds)
        host.backgroundColor = UIColor(white: 0, alpha: 0.32)
        host.isUserInteractionEnabled = true
        let step: CGFloat = 104
        let y0 = 540 - CGFloat(items.count) * step / 2
        for (i, label) in items.enumerated() {
            let b = StoryButton(frame: CGRect(x: 400, y: y0 + CGFloat(i) * step, width: 1120, height: 86))
            b.title = label
            b.fontSize = label.count > 18 ? 28 : 36
            b.onTap = { [weak self] in
                guard let self = self else { return }
                self.rt.result = i + 1
                self.choiceView?.removeFromSuperview()
                self.choiceView = nil
                done()
            }
            host.addSubview(b)
        }
        if help.count == items.count, help.contains(where: { $0 != "None" }) {
            dgLog("EventScene: WaitChoiceWithHelp help=\(help) (help buttons not rendered)\n")
        }
        choiceView = host
        addSubview(host)
        bringSubviewToFront(fadeLayer)
        if autoPlay {
            let g = gen
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                guard let self = self, self.gen == g, self.choiceView === host else { return }
                self.rt.result = 1
                self.choiceView?.removeFromSuperview()
                self.choiceView = nil
                done()
            }
        }
    }

    private func showPanel(title: String, text: String, image: String?, done: @escaping () -> Void) {
        panelView?.removeFromSuperview()
        panelDone = nil
        let host = UIView(frame: bounds)
        host.backgroundColor = .clear
        host.isUserInteractionEnabled = true
        let tap = TouchCatcher(frame: bounds)
        tap.onTap = { [weak self] _ in self?.dismissPanel() }
        host.addSubview(tap)
        let box = UIView(frame: CGRect(x: 360, y: 240, width: 1200, height: 600))
        box.backgroundColor = UIColor(white: 0.06, alpha: 0.94)
        box.layer.borderColor = UIColor(white: 0.8, alpha: 0.6).cgColor
        box.layer.borderWidth = 2
        box.layer.cornerRadius = 10
        box.isUserInteractionEnabled = false
        host.addSubview(box)
        let tw = UILabel(frame: CGRect(x: 40, y: 24, width: 1120, height: 56))
        tw.text = title
        tw.font = FontBook.shared.font(path: "Font_Heading", size: 40)
        tw.textColor = .white
        tw.textAlignment = .center
        box.addSubview(tw)
        if let img = image, let im = Res.shared.image(asset: img) {
            let iv = UIImageView(image: im)
            iv.frame = CGRect(x: 440, y: 96, width: 320, height: 320)
            iv.contentMode = .scaleAspectFit
            box.addSubview(iv)
        }
        let bw = UILabel(frame: CGRect(x: 60, y: image != nil ? 430 : 116, width: 1080, height: image != nil ? 140 : 420))
        bw.numberOfLines = 0
        bw.text = text
        bw.font = FontBook.shared.font(path: "Font_Main", size: 30)
        bw.textColor = .white
        bw.textAlignment = .center
        box.addSubview(bw)
        panelView = host
        panelDone = done
        addSubview(host)
        bringSubviewToFront(fadeLayer)
        if autoPlay {
            let g = gen
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                guard let self = self, self.gen == g, self.panelView === host else { return }
                self.dismissPanel()
            }
        }
    }

    private func dismissPanel() {
        guard let host = panelView else { return }
        host.removeFromSuperview()
        panelView = nil
        let d = panelDone
        panelDone = nil
        d?()
    }

    private func dismissStaff() {
        guard let host = staffView else { return }
        host.removeFromSuperview()
        staffView = nil
        staffTimer?.invalidate(); staffTimer = nil
        let d = staffDone
        staffDone = nil
        d?()
    }

    private func stageTapped(_ p: CGPoint) {
        if inDialogue {
            if dialogue.isDone { advanceDialogue() } else { dialogue.finishTyping() }
            return
        }
        if let d = waitNextDone {
            waitNextDone = nil
            autoTimer?.invalidate(); autoTimer = nil
            d()
            return
        }
        if staffDone != nil { dismissStaff() }
    }

    func dgRemoteTouchBegan(id: Int, point: CGPoint) {}
    func dgRemoteTouchMoved(id: Int, point: CGPoint) {}
    func dgRemoteTouchEnded(id: Int, point: CGPoint, cancelled: Bool) {
        if !cancelled { stageTapped(point) }
    }

    // MARK: movies

    private func playMovie(_ asset: String, loop: Bool, done: @escaping () -> Void) {
        movieView?.pause()
        movieView?.removeFromSuperview()
        movieView = nil
        guard let mv = MovieView(movie: asset, loop: loop) else {
            dgLog("EventScene: movie asset not found \(asset)\n")
            done()
            return
        }
        mv.frame = bounds
        mv.setAspectFill(true)
        movieHolder.addSubview(mv)
        mv.play()
        movieView = mv
        done()
    }

    private func showFlipbook(_ asset: String, loop: Bool) {
        flipView?.stop()
        flipView?.removeFromSuperview()
        flipView = nil
        let frames = Res.shared.frames(prefix: asset)
        if frames.isEmpty {
            dgLog("EventScene: flipbook frames not found \(asset)\n")
            return
        }
        let fv = FrameMovieView(frames: frames, fps: 10, loop: loop)
        fv.frame = bounds
        fv.clipsToBounds = true
        overlayHost.addSubview(fv)
        fv.start()
        flipView = fv
    }

    // MARK: ending / staff roll

    private func showEnding(_ cmd: ScriptCmd) {
        endingTree?.removeFromSuperview()
        endingTree = nil
        guard let def = WBStore.shared.screen("WB_Ending") else {
            dgLog("EventScene: WB_Ending missing\n")
            return
        }
        let tree = WBTreeView(screen: def)
        tree.frame = bounds
        tree.isUserInteractionEnabled = false
        let asset = cmd.s(0, "Image")
        let full = cmd.s(5, "Layout") == "Full"
        if !asset.isEmpty {
            tree.setImage("PictureImage", asset)
            tree.setImage("FullPictureImage", asset)
        }
        let (heading, _) = cmd.t(1, "Heading")
        let (voice, vkey) = cmd.t(2, "Voice")
        let (name, _) = cmd.t(3, "Name")
        tree.show("FullPictureScaleBox", full)
        tree.show("PictureSizeBox", !full)
        tree.show("FullVoiceBand", full)
        tree.show("FullVoiceText", full)
        tree.show("FullNameBand", full)
        tree.setText("FullVoiceText", voice)
        tree.setText("NameText", name)
        tree.setOpacity("RootCanvas", 0)
        tree.alpha = 0
        endingTree = tree
        addSubview(tree)
        bringSubviewToFront(fadeLayer)
        let fade = dgFast ? 0.01 : max(0.01, Double(cmd.f(4, "FadeSeconds", 0.3)))
        UIView.animate(withDuration: fade, animations: { tree.alpha = 1 }, completion: { _ in tree.setOpacity("RootCanvas", 1) })
        if traceEnabled { dgLog("EventScene: ShowEnding \(asset) full=\(full) heading=\(heading) name=\(name)\n") }
        AudioEngine.shared.dialogueVoice(vkey)
    }

    private func hideEnding(fade: Double, keep: Double, done: @escaping () -> Void) {
        guard let tree = endingTree else {
            waitSeconds(max(0, fade + keep), done: done)
            return
        }
        let d = dgFast ? 0.01 : max(0.01, fade)
        UIView.animate(withDuration: d, animations: { tree.alpha = 0 }, completion: { [weak self] _ in
            guard let self = self else { return }
            let k = dgFast ? 0.0 : max(0, keep)
            let g = self.gen
            DispatchQueue.main.asyncAfter(deadline: .now() + k) {
                guard self.gen == g else { return }
                if self.endingTree === tree {
                    tree.removeFromSuperview()
                    self.endingTree = nil
                }
                done()
            }
        })
    }

    private func staffText(asset: String) -> String {
        let raw = Res.shared.dataJSON("data/Game/EventScript/StaffRoll/\(asset).json") ?? Res.shared.dataJSON("data/StaffRoll/\(asset).json")
        var out: [String] = []
        func walk(_ v: Any?) {
            if let s = v as? String {
                if !s.isEmpty { out.append(s) }
            } else if let a = v as? [Any] {
                for x in a { walk(x) }
            } else if let d = v as? JObj {
                for k in d.keys.sorted() { walk(d[k]) }
            }
        }
        walk(raw)
        if out.isEmpty { return asset }
        return out.prefix(40).joined(separator: "\n")
    }

    private func showStaffRoll(_ cmd: ScriptCmd, done: @escaping () -> Void) {
        dismissStaff()
        staffDone = nil
        let asset = cmd.s(0, "Roll")
        let host = TouchCatcher(frame: bounds)
        host.backgroundColor = UIColor(white: 0, alpha: 0.78)
        host.onTap = { [weak self] _ in self?.dismissStaff() }
        let l = UILabel(frame: CGRect(x: 160, y: 120, width: 1600, height: 840))
        l.numberOfLines = 0
        l.textAlignment = .center
        l.font = FontBook.shared.font(path: "Font_Heading", size: 38)
        l.textColor = .white
        l.text = "STAFF ROLL\n\n" + staffText(asset: asset) + "\n\n(tap to continue)"
        host.addSubview(l)
        staffView = host
        staffDone = done
        addSubview(host)
        bringSubviewToFront(fadeLayer)
        if autoPlay || dgFast {
            let g = gen
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                guard let self = self, self.gen == g else { return }
                self.dismissStaff()
            }
        }
    }

    // MARK: opcode dispatch (DGScript.cpp DoNow / Do)

    func rtPerform(_ cmd: ScriptCmd, script: String, pc: Int, rt: ScriptRuntime, done: @escaping () -> Void) -> Bool {
        let op = cmd.name
        switch op {
        // ---- audio (DGScript.cpp:730-734) ----
        case "PlayBGM":
            let sound = cmd.s(0, "Sound")
            if !sound.isEmpty {
                AudioEngine.shared.scriptPlayBGM(sound, fadeIn: Float(cmd.f(1, "FadeInTime", 1)), fadeOut: Float(cmd.f(2, "FadeOutTime", 1)), keepAfterScript: cmd.b(3, "bKeepAfterScriptEnd"), owner: owner)
            }
            done(); return true
        case "StopBGM":
            AudioEngine.shared.eventBGMEnd(fadeOut: Float(cmd.f(0, "FadeOutTime", 1)), owner: owner)
            done(); return true
        case "SetBGMVolume":
            AudioEngine.shared.musicLevel(Float(cmd.f(0, "Volume", 1)), duration: Float(cmd.f(1, "Duration", 0.5)), owner: owner)
            done(); return true
        case "SetChallengeBGMLevel":
            AudioEngine.shared.musicLevel(Float(cmd.f(0, "Level", 1)), duration: Float(cmd.f(1, "Duration", 0.3)), owner: owner)
            done(); return true
        case "PlaySE":
            let sound = cmd.s(0, "Sound")
            if !sound.isEmpty {
                let named = cmd.s(2, "Name")
                AudioEngine.shared.playSE(sound, volume: Float(cmd.f(1, "Volume", 1)), loop: cmd.b(3, "Loop", false), fadeIn: Float(cmd.f(4, "FadeInTime", 0)), named: named.isEmpty ? nil : named)
            }
            done(); return true
        case "StopSE":
            let name = cmd.s(0, "Name")
            if !name.isEmpty { AudioEngine.shared.stopNamed(name, fade: Float(max(0.02, cmd.f(1, "FadeOutTime", 0.5)))) }
            done(); return true
        case "SetVoiceEffect", "ClearVoiceEffect":
            ack(op); done(); return true

        // ---- dialogue ----
        case "Dialogue", "VoiceSyncDialogue":
            startDialogue(cmd, noVoice: false, done: done); return true
        case "DialogueNoVoice", "AcceptDialogue", "ChoiceDialogue":
            startDialogue(cmd, noVoice: true, done: done); return true
        case "WaitNext":
            if autoPlay { waitSeconds(0.12, done: done); return true }
            waitNextDone = done
            return true
        case "WaitChoice", "WaitChoiceWithHelp":
            let items = cmd.texts(0, "Choices")
            let help = cmd.strings(-1, "Help")
            showChoice(items, help: help, done: done)
            return true
        case "WaitConfirm":
            showConfirm(cmd, done: done)
            return true
        case "WaitEvent":
            ack(op); waitSeconds(0.1, done: done); return true

        // ---- fades / screen ----
        case "FadeIn":
            let t = cmd.f(0, "Time", 0.5)
            if dgFast || rt.skip { fadeLayer.alpha = 0; fadeLayer.isHidden = true; done(); return true }
            fadeLayer.isHidden = false
            if fadeLayer.alpha <= 0 { fadeLayer.alpha = 1 }
            animateLayer(fadeLayer, to: 0, duration: t, wait: cmd.b(-1, "Wait", true), hideAtZero: true, done: done)
            return true
        case "FadeOut":
            let t = cmd.f(0, "Time", 0.5)
            if dgFast || rt.skip { fadeLayer.alpha = 1; fadeLayer.isHidden = false; done(); return true }
            fadeLayer.isHidden = false
            animateLayer(fadeLayer, to: 1, duration: t, wait: cmd.b(-1, "Wait", true), hideAtZero: false, done: done)
            return true
        case "WhiteOut":
            whiteLayer.isHidden = false
            animateLayer(whiteLayer, to: 1, duration: cmd.f(0, "Time", 0.5), wait: cmd.b(-1, "Wait", true), hideAtZero: false, done: done)
            return true
        case "HideWhiteOut":
            animateLayer(whiteLayer, to: 0, duration: cmd.f(0, "Time", 0.5), wait: cmd.b(-1, "Wait", true), hideAtZero: true, done: done)
            return true
        case "SetScreenDark":
            screenDark.isHidden = false
            done(); return true
        case "ResetScreenDark":
            screenDark.isHidden = true
            done(); return true
        case "ShowNoise":
            noiseView.isHidden = false; done(); return true
        case "HideNoise":
            noiseView.isHidden = true; done(); return true

        // ---- comic / screen images ----
        case "StartComic", "StartComicNoSkip":
            comicImage.isHidden = false
            done(); return true
        case "EndComic":
            comicImage.isHidden = true
            comicImage.transform = .identity
            comicBlack.isHidden = true
            comicBlack.alpha = 0
            comicOffset = .zero
            comicScale = 1
            done(); return true
        case "ChangeComicImage":
            let asset = cmd.s(0, "Image")
            comicImage.isHidden = false
            comicImage.transform = CGAffineTransform(scaleX: comicScale, y: comicScale).translatedBy(x: comicOffset.x / max(0.01, comicScale), y: comicOffset.y / max(0.01, comicScale))
            if let img = Res.shared.image(asset: asset) {
                comicImage.image = img
            } else {
                comicImage.image = nil
                if traceEnabled { dgLog("EventScene: ChangeComicImage asset not found \(asset) in \(scriptName)\n") }
            }
            comicImage.contentMode = cmd.b(-1, "FullMode", false) ? .scaleToFill : .scaleAspectFit
            done(); return true
        case "MoveComicImage":
            let off = cmd.v2(-1, "Offset", .zero)
            let sc = CGFloat(cmd.f(-1, "Scale", Double(comicScale)))
            let dur = cmd.f(-1, "Duration", 0.5)
            let dx = off.x / 100 * bounds.width
            let dy = off.y / 100 * bounds.height
            comicOffset = CGPoint(x: dx, y: dy)
            comicScale = sc
            let target = CGAffineTransform(scaleX: sc, y: sc).translatedBy(x: dx / max(0.01, sc), y: dy / max(0.01, sc))
            if dgFast || dur <= 0 { comicImage.transform = target; done(); return true }
            UIView.animate(withDuration: dur, delay: 0, options: [.curveEaseInOut], animations: { self.comicImage.transform = target }, completion: { _ in done() })
            return true
        case "ComicBlackOut":
            comicBlack.isHidden = false
            animateLayer(comicBlack, to: 1, duration: cmd.f(0, "Time", 0), wait: true, hideAtZero: false, done: done)
            return true
        case "HideComicBlackOut":
            animateLayer(comicBlack, to: 0, duration: cmd.f(0, "Time", 0.3), wait: true, hideAtZero: true, done: done)
            return true
        case "SetComicDialoguePosition":
            if cmd.b(1, "Reset", false) {
                dialogue.frame = CGRect(x: 240, y: 800, width: 1440, height: 200)
            } else {
                let p = cmd.v2(0, "Position", CGPoint(x: 50, y: 70))
                let cx = CGFloat(p.x / 100) * bounds.width
                let cy = CGFloat(p.y / 100) * bounds.height
                let y = max(0, min(bounds.height - 200, cy - 100))
                dialogue.frame = CGRect(x: max(20, cx - 720), y: y, width: 1440, height: 200)
            }
            done(); return true
        case "ShowComicImageOverlay":
            showNamedImage(cmd, into: &overlayViews, host: overlayHost, defaultCenter: CGPoint(x: 50, y: 62), defaultHeight: 22)
            done(); return true
        case "ShowComicChromaKey":
            showNamedImage(cmd, into: &overlayViews, host: overlayHost, defaultCenter: CGPoint(x: 50, y: 50), defaultHeight: 100)
            done(); return true
        case "ShowScreenImage":
            showNamedImage(cmd, into: &screenImages, host: overlayHost, defaultCenter: CGPoint(x: 50, y: 50), defaultHeight: 100)
            done(); return true
        case "HideScreenImage":
            let key = cmd.s(0, "Name")
            if let v = screenImages[key] { v.removeFromSuperview(); screenImages.removeValue(forKey: key) }
            done(); return true
        case "ShowGlowImage":
            let asset = cmd.s(0, "Image")
            if let im = Res.shared.image(asset: asset) {
                let pos = cmd.v2(-1, "Position", CGPoint(x: 50, y: 50))
                let h = max(20, CGFloat(cmd.f(-1, "Height", 34)) / 100 * bounds.height)
                let w = h * (im.size.width / max(1, im.size.height))
                let iv = UIImageView(image: im)
                iv.bounds = CGRect(x: 0, y: 0, width: w, height: h)
                iv.center = CGPoint(x: CGFloat(pos.x / 100) * bounds.width, y: CGFloat(pos.y / 100) * bounds.height)
                iv.transform = CGAffineTransform(rotationAngle: CGFloat(cmd.f(-1, "Angle", 0)) * .pi / 180)
                iv.alpha = 0
                glowHost.addSubview(iv)
                glowViews.append(iv)
                UIView.animate(withDuration: dgFast ? 0.01 : max(0.01, cmd.f(-1, "FadeSeconds", 0.5))) { iv.alpha = 1 }
            }
            done(); return true
        case "HideGlowImages":
            glowViews.forEach { $0.removeFromSuperview() }
            glowViews.removeAll()
            done(); return true

        // ---- movies / flipbooks / staff roll ----
        case "PlayMovie", "PlaySkillMovie":
            let asset = op == "PlayMovie" ? cmd.s(0, "Movie") : cmd.s(0, "Movie")
            let name = asset.isEmpty ? cmd.s(0, "Image") : asset
            playMovie(name, loop: cmd.b(-1, "Loop", false), done: done)
            return true
        case "StopMovie":
            movieView?.pause()
            movieView?.removeFromSuperview()
            movieView = nil
            done(); return true
        case "PauseMovie":
            movieView?.pause()
            done(); return true
        case "PlayFullscreenMovie":
            let asset = cmd.s(0, "Movie")
            let name = asset.isEmpty ? cmd.s(0, "Image") : asset
            playMovie(name, loop: cmd.b(-1, "Loop", false), done: done)
            return true
        case "WaitMovieTime":
            let t = cmd.f(0, "Time", 0)
            if t > 0 { waitSeconds(t, done: done); return true }
            if let mv = movieView {
                mv.onEnded = { done() }
                return true
            }
            done(); return true
        case "WaitFullscreenMovie":
            if let mv = movieView {
                mv.onEnded = { done() }
                return true
            }
            waitSeconds(0.1, done: done)
            return true
        case "HideFullscreenMovie":
            movieView?.pause()
            movieView?.removeFromSuperview()
            movieView = nil
            done(); return true
        case "ShowComicFlipbook", "PlayFullscreenFlipbook":
            showFlipbook(cmd.s(0, "Image"), loop: op == "PlayFullscreenFlipbook" ? cmd.b(-1, "Loop", true) : false)
            done(); return true
        case "StopFullscreenFlipbook":
            flipView?.stop()
            flipView?.removeFromSuperview()
            flipView = nil
            done(); return true
        case "PlayStaffRoll":
            showStaffRoll(cmd, done: done)
            return true

        // ---- endings and retry (DGScript.cpp:769-770, 916-934) ----
        case "AchieveEnding":
            let n = cmd.i(0, "ID", 1)
            G.endings |= 1 << n
            G.endings_run |= 1 << n
            if !dgProgress.endings.contains(n) { dgProgress.endings.append(n) }
            if n >= 10 { dgProgress.challengeUnlocked = true }
            if !endingAchieved.contains(n) { endingAchieved.append(n) }
            dgLog("EventScene: AchieveEnding \(n) endings=\(G.endings) run=\(G.endings_run)\n")
            save_run()
            done(); return true
        case "ShowEnding":
            showEnding(cmd)
            done(); return true
        case "HideEnding":
            hideEnding(fade: cmd.f(0, "FadeSeconds", 0.3), keep: cmd.f(1, "KeepBackSeconds", 0), done: done)
            return true
        case "ShowDeathCall", "HideDeathCall":
            ack(op); done(); return true
        case "RetryFromLastBattleOnRetry":
            retryFrom = 1; done(); return true
        case "RetryFromSearchOnRetry":
            retryFrom = 2; done(); return true
        case "RetryFromPreviousSearchOnRetry":
            retryFrom = 3; done(); return true

        // ---- growth / tutorial / items ----
        case "ShowGrowthScreen", "ShowGrowthScreenLeftOnly":
            let leftOnly = op.hasSuffix("LeftOnly")
            let (retryText, _) = cmd.t(0, "RetryText")
            if let g = onShowGrowth {
                g(retryText, leftOnly)
            } else if traceEnabled {
                dgLog("EventScene: growth screen requested retry=\(retryText) leftOnly=\(leftOnly)\n")
            }
            done(); return true
        case "ShowLevelUp":
            ack(op); done(); return true
        case "ShowBlackBelt":
            // DGScript.cpp:933: WB_MessageBlackBelt banner for 2.3s.
            showPanel(title: "", text: cmd.t(0, "Text").text, image: nil) {
                done()
            }
            return true
        case "ShowTutorial":
            if autoPlay { done(); return true }
            showPanel(title: cmd.t(0, "Title").text, text: cmd.t(1, "Text").text, image: nil, done: done)
            return true
        case "ShowItemGet":
            if autoPlay { done(); return true }
            showPanel(title: cmd.t(0, "Title").text, text: cmd.t(1, "Text").text, image: cmd.s(2, "Image"), done: done)
            return true
        case "ShowSoulResult", "ShowRabbitMemo", "ShowTipsList":
            ack(op); done(); return true

        // ---- search / main-game routing ----
        case "StartSearchMode", "ResumeSearchMode":
            ack("\(op) win=\(cmd.b(-1, "Win", true)) event=\(cmd.b(-1, "EventScene", false))")
            done(); return true
        case "StartMainGame", "EndMainGame", "RestartMainGame":
            ack(op); done(); return true
        case "AdvanceChallengeRounds":
            challenge_skip(cmd.i(0, "Count", 5))
            sync_progress()
            done(); return true
        case "ApproveLevelAdvance", "ApplyBattleStartBonus", "ShowLevelRoundBanner":
            ack(op); done(); return true
        case "Log":
            dgLog("Script \(scriptName): \(cmd.t(0, "Message").text)\n")
            done(); return true
        case "CallFunction":
            ack("\(op) \(cmd.s(0, "Function"))"); done(); return true
        case "EnablePlayerControl":
            onPlayerControl?(true); ack(op); done(); return true
        case "DisablePlayerControl", "LockInput":
            onPlayerControl?(false); ack(op); done(); return true
        case "ShowInputGuide", "HideInputGuide", "UseBarDrink":
            ack(op); done(); return true

        // ---- 3D bar / Fam / player / board / HUD ops: acknowledged (no 3D stage in EventScene) ----
        case "PlayFamAnim", "PlayFamAnimNoVoice", "PlayFamAnimKeepCamera", "PreloadFamAnim",
             "PlaySearchFamAnim", "ShowSearchFam", "HideSearchFam", "PlayFamTrickCutIn", "PreloadFamTrickCutIn",
             "PlayPlayerAnim", "HidePlayerAnim", "SpawnActor", "DestroyActor", "VanishActor", "SetActorTexture",
             "SpawnEffect", "StopEffect", "StopEffectImmediate", "PreloadClass", "PreloadMovie", "HideFrame",
             "RemoveAllGlasses", "AddGlass", "WaitSelectGlass", "ShowSelectGlassGuide", "HideSelectGlassGuide",
             "SetGlassLabel", "ArrangeGlassesSymmetric", "BreakAllGlasses", "WaitPickKeyItems",
             "TiltBoard", "ShowOverkillBonus", "HideOverkillBonus", "AddCoinBattleWin", "AddCoin", "HideCoin",
             "ShowBoard", "HideBoard", "ShowBoardDrinkPreview", "ShowBoardPlayerAlcoholMaxPreview",
             "PrepareBoardDrinkPreview", "BoardFaceToCamera", "BoardEndFaceToCamera", "EndBoardDrinkPreview",
             "ShowMainGameHud", "HideSubLevel", "ShowSubLevel",
             "SetCameraOffset", "ResetCameraOffset", "ReleaseWinCamera", "SetCameraFOV",
             "SetVignette", "ResetVignette", "SetDepthOfField", "ResetDepthOfField", "SetPresentationLevel",
             "CameraShake", "RadialBlur", "WaitCameraFade", "EnableDrunkEffect", "SetDrunkEffectLevel",
             "SetKeyItemDisplayHidden", "SetGoddessFragmentDisplayHidden", "SetPlayerLocation", "SetPlayerRotation",
             "WarpPlayer", "SetPlayerInFamRoom", "SetFamInRoom", "SetFamRoomDocumentsRead", "ClearFamRoomMorningTalk",
             "MarkTipAcquired", "MarkPaintingSeen", "RecordOneNight", "CountUpFamAlcoholMax", "Achievement":
            ack(op); done(); return true

        default:
            return false
        }
    }

    private func showNamedImage(_ cmd: ScriptCmd, into store: inout [String: UIImageView], host: UIView, defaultCenter: CGPoint, defaultHeight: CGFloat) {
        let asset = cmd.s(0, "Image")
        let key = asset.isEmpty ? "overlay" : asset
        store[key]?.removeFromSuperview()
        guard let im = Res.shared.image(asset: asset) else {
            if traceEnabled { dgLog("EventScene: image asset not found \(asset) in \(scriptName)\n") }
            return
        }
        let c = cmd.v2(-1, "Center", defaultCenter)
        let h = max(20, CGFloat(cmd.f(-1, "Height", Double(defaultHeight))) / 100 * bounds.height)
        let w = h * (im.size.width / max(1, im.size.height))
        let iv = UIImageView(image: im)
        iv.bounds = CGRect(x: 0, y: 0, width: w, height: h)
        iv.center = CGPoint(x: CGFloat(c.x / 100) * bounds.width, y: CGFloat(c.y / 100) * bounds.height)
        iv.transform = CGAffineTransform(rotationAngle: CGFloat(cmd.f(-1, "Angle", 0)) * .pi / 180)
        iv.alpha = 0
        host.addSubview(iv)
        store[key] = iv
        UIView.animate(withDuration: dgFast ? 0.01 : max(0.01, cmd.f(-1, "FadeSeconds", 0.2))) { iv.alpha = 1 }
    }

    private func showConfirm(_ cmd: ScriptCmd, done: @escaping () -> Void) {
        confirmTree?.removeFromSuperview()
        guard let node = WBStore.shared.component("WB_Setting_Confirm") else {
            rt.result = 1
            done()
            return
        }
        let dlg = WBTreeView(component: node)
        dlg.frame = bounds
        let (msg, _) = cmd.t(0, "Text")
        if !msg.isEmpty { dlg.setText("MessageText", msg) }
        dlg.onClick("YesButton") { [weak self, weak dlg] in
            dlg?.removeFromSuperview()
            self?.confirmTree = nil
            self?.rt.result = 1
            done()
        }
        dlg.onClick("NoButton") { [weak self, weak dlg] in
            dlg?.removeFromSuperview()
            self?.confirmTree = nil
            self?.rt.result = 0
            done()
        }
        confirmTree = dlg
        addSubview(dlg)
        bringSubviewToFront(fadeLayer)
        if autoPlay {
            let g = gen
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self, weak dlg] in
                guard let self = self, self.gen == g, self.confirmTree === dlg else { return }
                dlg?.removeFromSuperview()
                self.confirmTree = nil
                self.rt.result = 1
                done()
            }
        }
    }
}
