import UIKit

// MARK: - Text helpers

func sysT(_ k: String) -> String { TextDB.shared.text(table: "System", key: k) }
func uiT(_ k: String) -> String { TextDB.shared.text(table: "UI", key: k) }
func evT(_ k: String) -> String { TextDB.shared.text(table: "Event", key: k) }
func helpT(_ k: String) -> String { TextDB.shared.text(table: "Help", key: k) }
func storySplit(_ s: String) -> [String] {
    s.replacingOccurrences(of: "\r", with: "").components(separatedBy: "\n").filter { !$0.isEmpty }
}
var dgFast: Bool { ProcessInfo.processInfo.environment["DG_INSTANT"] != nil }
/// Debug hooks mirroring the original test flags (-DGResult=, -DGLevel=, ...): read once at launch.
var dgForcedResult: Int = Int(ProcessInfo.processInfo.environment["DG_RESULT"] ?? "0") ?? 0
var dgDebugSeedsPending = true

// MARK: - DialogueRunner

final class DialogueRunner {
    let text: StoryText
    let lines: [[String]]
    /// Optional per-line voice key (DGScript.cpp:867-871: Dialogue text key -> /Game/Bacchus/Audio/Voice/<key>).
    let voices: [[String]]
    let cps: CGFloat
    let autoDelay: Double
    var autoAdvance: Bool
    var idx = -1
    var cancelled = false
    var finished = false
    var paused = false
    var onFinish: (() -> Void)?
    var onLineShown: ((Int) -> Void)?

    init(text: StoryText, lines: [[String]], cps: CGFloat = 24, autoDelay: Double = 2.2, autoAdvance: Bool = true, voices: [[String]] = [], onLineShown: ((Int) -> Void)? = nil) {
        self.text = text
        self.lines = lines
        self.voices = voices
        self.cps = cps
        self.autoDelay = autoDelay
        self.autoAdvance = autoAdvance
        self.onLineShown = onLineShown
    }

    func start() { next() }

    func next() {
        guard !cancelled, !finished else { return }
        idx += 1
        if idx >= lines.count { finish(); return }
        if idx > 0 { onLineShown?(idx) }
        text.storyLines = lines[idx]
        text.instant = dgFast
        startVoice(idx)
        text.startTyping(cps: cps) { [weak self] in
            guard let self = self, !self.cancelled else { return }
            if self.autoAdvance { self.schedule() }
        }
    }

    private func schedule() {
        let my = idx
        DispatchQueue.main.asyncAfter(deadline: .now() + autoDelay) { [weak self] in
            guard let self = self, !self.cancelled, !self.finished, !self.paused, self.idx == my, self.text.isDone else { return }
            self.next()
        }
    }

    func tap() {
        guard !cancelled, !finished, !paused else { return }
        if text.isDone {
            next()
        } else {
            text.finishTyping()
            if autoAdvance { schedule() }
        }
    }

    /// Pauses auto-advance and tap handling (used while a confirmation dialog is open).
    func pause() {
        paused = true
    }

    /// Resumes after pause(); if the current line already finished typing, re-schedules advance.
    func resume() {
        guard paused else { return }
        paused = false
        if autoAdvance && !cancelled && !finished && text.isDone { schedule() }
    }

    /// jumps to the n-th line (0-based) instantly
    func jump(to n: Int) {
        guard !cancelled, !finished, n >= 0, n < lines.count else { return }
        idx = n
        if idx > 0 { onLineShown?(idx) }
        text.storyLines = lines[idx]
        text.instant = true
        startVoice(idx)
        text.startTyping(cps: cps) { [weak self] in
            guard let self = self, !self.cancelled, self.autoAdvance else { return }
            self.schedule()
        }
    }

    /// DGScript.cpp:326-327 Say(): VoiceStop(false) then Speak(key); empty/missing key = no voice.
    private func startVoice(_ n: Int) {
        guard voices.indices.contains(n), let key = voices[n].first, !key.isEmpty else { return }
        AudioEngine.shared.dialogueVoice(key)
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        AudioEngine.shared.stopVoice()
        text.stop()
        let cb = onFinish
        onFinish = nil
        cb?()
    }

    func cancel() {
        cancelled = true
        finished = true
        AudioEngine.shared.stopVoice()
        text.stop()
    }
}

// MARK: - StageVC

final class StageVC: UIViewController {
    static weak var current: StageVC?
    let stage = UIView()
    /// H10: live remote-touch capture per viewer finger id (target + last stage point + move count).
    private struct RemoteCapture {
        let target: UIView
        var lastStagePoint: CGPoint
        var moves: Int = 0
    }
    private var remoteTouches: [Int: RemoteCapture] = [:]
    /// Rate-limit keys for `DGTOUCH` bridge telemetry (`moves-<id>`, `orphan-<id>`, `suspended`, ...).
    private var remoteLogAt: [String: CFTimeInterval] = [:]
    private var remoteOrphanMoves = 0
    private var current: AnyObject?
    private var battle: BattleView?
    var difficultyChosen = 0
    /// DGMenus.cpp:159/163 UDGUI::bChallenge: Continue clears it, Button_Challenge sets it (G12).
    var challengeRun = false
    var level = 1
    var runner: DialogueRunner?
    /// Strong owner for the current comic host. Without this, `host` (only captured weakly in
    /// onFinish/onTap callbacks) deallocates as soon as presentComic returns, so the end of the
    /// last dialogue line silently fails `guard let host = host` and the comic screen never advances.
    var comicHost: ComicHost?
    var walkVC: BarWalkController?
    var walkGuide: WBTreeView?
    var barView: BarStageView?
    var searchScene: SearchSceneController?
    var selectGuide: WBTreeView?
    var handTree: WBTreeView?
    var settings: SettingsController?
    /// G04: current data-driven event host (`presentEvent`), cancelled by `clearStage`.
    var eventScene: EventScene?
    private var selectPicked = false
    var screenToken = 0
    var debugScreen: String? = nil
    /// The current run_t has been set up by UDGUI::NewGame / UDGDirector::LoadRun since the title screen.
    var runPrepared = false
    // G11 front-end state (implemented in FrontEnd.swift)
    var titleTree: WBTreeView?
    var titleBG: UIView?
    var titleDialogue: TitleDialogue?
    var titleLocked = false
    var titleAsking = false
    var bChallenge = false
    var pendingNewDifficulty = 0
    var challengeChoice: WBNodeView? = nil
    var diffVC: DifficultyController?
    var langTree: WBTreeView?
    var langChosen = 0
    var langFam: MovieView?
    var bootTree: WBTreeView?
    var bootFam: MovieView?
    var bootMovie: MovieView?
    var bootPhase = 0
    /// G14: DialogueRunner was running when the app went inactive/background (snapshot for resume).
    private var dgRunnerWasRunning = false
    /// G14: Flow timers/animations that come due while the platform is suspended, run in order on resume.
    private var dgDeferred: [() -> Void] = []
    /// Strong owners for G06 debug screens opened via DG_SCREEN (Mac simulator screenshots).
    private var g06DebugHold: [AnyObject] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        StageVC.current = self
        view.backgroundColor = .black
        stage.frame = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        stage.backgroundColor = .black
        stage.clipsToBounds = true
        view.addSubview(stage)
        TextDB.shared.setLanguage(Settings.shared.effectiveLanguage)
        progress_load()
        g06SaveSystemInstall()
        PlatformLifecycle.shared.noteProgressLoaded()
        // UDGUI startup routing: "Language" when Settings->Language.IsEmpty(), else "Boot" -> Title.
        // Debug capture / self-test launches keep going straight to the title as before.
        let env = ProcessInfo.processInfo.environment
        let debugTitle = env["DG_SCREEN"] != nil || env["DG_V12SELFTEST"] != nil || env["DG_V12SETTEST"] != nil
        if debugTitle {
            showTitle()
        } else if Settings.shared.language.isEmpty {
            showLanguageSelect()
        } else {
            showBoot()
        }
        if ProcessInfo.processInfo.environment["DG_V12SELFTEST"] != nil { v12_rules_selftest() }
        if ProcessInfo.processInfo.environment["DG_V12SETTEST"] != nil { v12_settings_selftest() }
        if let scr = ProcessInfo.processInfo.environment["DG_SCREEN"] {
            debugScreen = scr
            if let d = ProcessInfo.processInfo.environment["DG_DIFFICULTY"], let v = Int(d) { difficultyChosen = v }
            if let l = ProcessInfo.processInfo.environment["DG_LEVEL"], let v = Int(l) { level = v }
            let step = Int(ProcessInfo.processInfo.environment["DG_STEP"] ?? "0") ?? 0
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                switch scr {
                case "difficulty": self.openDifficulty()
                case "boot": self.showBoot()
                case "language": self.showLanguageSelect()
                case "door": self.showDoorCard()
                case "comic0": self.showComicOpen()
                case "comic1": self.showComicKeys()
                case "corridor": self.showCorridorMovie()
                case "walk": self.showWalkOpening(step: step)
                case "bar": self.showBarScene(step: step)
                case "search": self.showSearchScene(step: step)
                case "glass": self.showGlassCheersScene()
                case "comic080": self.showComicHome()
                case "comic095": self.showLaughScene(step: step)
                case "comic100": self.showComicTempt(showChoice: step == 1)
                case "choice": self.showComicTempt(showChoice: true)
                case "fullcg": self.showFullCG(refuse: step != 1, step: step)
                case "match": self.startMatch(tutorial: false)
                case "tutorial": self.startMatch(tutorial: true)
                case "event":
                    let ev = ProcessInfo.processInfo.environment["DG_EVENT"] ?? "CS_EVENT_010_00"
                    self.presentEvent(ev, eventId: "debug:" + ev)
                case "ending":
                    self.presentEvent("CS_Battle_GameOver", eventId: "debug:ending")
                case "credits":
                    // G05/H11: title credits overlay (same path as title Button_Credits -> CreditsController).
                    self.titleCreditsPressed()
                case "challenge":
                    // DGUI.cpp:164 DG_SCREEN=Challenge -> D->NewChallenge(); D->Begin(true).
                    self.challengeRun = true
                    native_new_challenge()
                    self.runPrepared = true
                    self.level = max(1, G.level)
                    self.startMatch(tutorial: false)
                case "intro": self.startIntro()
                case "settings":
                    self.openSettings()
                    self.settingsDebugStep(step)
                default: self.g06DebugScreen(scr, step: step)
                }
            }
        }
    }
    /// G06 debug entry points for Mac simulator screenshots (`DG_SCREEN=...`, optional `DG_STEP`):
    /// tricklist, soultrickresult, soulresult, soultrickhelp, tips, tutorial, itemget, keyitem,
    /// choicesimple, searchhud, banner, blackbelt, deathcall, toast, titleconfirm, challenge,
    /// rewardaccept (unattested WB_RewardAcceptDialogue render check).
    /// These only mount the real WB screen controllers on the stage; no gameplay state is faked.
    private func g06DebugScreen(_ scr: String, step: Int) {
        dgLog("G06 debug screen=\(scr) step=\(step) save={\(g06SaveSummaryLine())}\n")
        switch scr {
        case "tricklist", "soultrickresult":
            guard let c = G06TrickListController(screenName: scr == "tricklist" ? "WB_TrickList" : "WB_SoulTrickResult") else { return }
            c.tree.frame = stage.bounds
            stage.addSubview(c.tree)
            g06DebugHold.append(c)
            if let f = c.firstFocus() { c.tree.focus(f, quiet: true) }
        case "soulresult":
            if let c = G06SoulResultController(host: stage) { g06DebugHold.append(c) }
        case "soultrickhelp":
            if let c = G06SoulTrickHelpController(host: stage, cards: step > 0 ? [1, 2] : [1, 2, 3]) { g06DebugHold.append(c) }
        case "tips":
            if let c = G06TipsController(host: stage) { g06DebugHold.append(c) }
        case "tutorial":
            if let c = g06ShowTutorial(host: stage, table: "Help", titleKey: "HELP_000_TITLE", bodyKey: "HELP_000_TEXT") { g06DebugHold.append(c) }
        case "itemget":
            if let c = G06ItemGetController(host: stage, title: g06KeyItemTitle(K_GOLD), text: g06KeyItemText(K_GOLD), imageAsset: g06KeyItemAsset(K_GOLD)) { g06DebugHold.append(c) }
        case "keyitem":
            if let c = g06ShowKeyItemInfo(host: stage, bit: K_GOLD) { g06DebugHold.append(c) }
        case "choicesimple":
            let opts = [progressionChallengeContinueLabel(wins: 2), progressionChallengeNewGameLabel()]
            if let c = G06ChoiceSimpleController(host: stage, options: opts, onPick: { i in dgLog("G06 debug choicesimple pick=\(i)\n") }) { g06DebugHold.append(c) }
        case "searchhud":
            if let c = G06SearchHudController(host: stage) { g06DebugHold.append(c) }
        case "banner":
            if let c = G06SearchBannerController.show(host: stage, level: 2, round: 1) { g06DebugHold.append(c) }
        case "blackbelt":
            if let c = G06BlackBeltController.showBlackBelt(host: stage, text: g06UI("SYS_05BTN_TTL_010")) { g06DebugHold.append(c) }
        case "deathcall":
            if let c = G06BlackBeltController.showDeathCall(host: stage, text: g06UI("SYS_AUTOSAVE_000")) { g06DebugHold.append(c) }
        case "toast":
            if let c = G06AutoSaveToastController.show(host: stage, notSaved: step > 0) { g06DebugHold.append(c) }
        case "titleconfirm":
            presentConfirm(message: uiT("SYS_05BTN_TTL_080"),
                           onYes: { dgLog("G06 debug titleconfirm answer=1\n") },
                           onNo: { dgLog("G06 debug titleconfirm answer=0\n") })
        case "challenge":
            titleChallengePressed()
        case "rewardaccept":
            // No attested trigger or localized strings exist for WB_RewardAcceptDialogue (see RewardAcceptUI.swift);
            // render check only, using existing localized UI strings as caller-supplied sample content.
            if let c = G06RewardAcceptController(host: stage, heading: uiT("SYS_05BTN_TTL_080"), mainText: uiT("SYS_05BTN_TTL_081"), subText: uiT("SYS_AUTOSAVE_000")) { g06DebugHold.append(c) }
        default:
            dgLog("G06 debug screen \(scr) unknown\n")
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let b = view.bounds
        guard b.width > 0, b.height > 0 else { return }
        let s = min(b.width / 1920, b.height / 1080)
        stage.transform = .identity
        stage.bounds = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        stage.center = CGPoint(x: b.midX, y: b.midY)
        stage.transform = CGAffineTransform(scaleX: s, y: s)
    }
    override var prefersStatusBarHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
    override var shouldAutorotate: Bool { true }

    // MARK: live viewer bridge (remote touch + frame snapshot)

    private func dgDescribeView(_ v: UIView) -> String {
        if let w = v as? WBTreeView { return "WBTreeView(\(w.screenName))" }
        if let n = v as? WBNodeView { return "WBNodeView(\(n.node.name))" }
        return String(describing: type(of: v))
    }

    /// H10: rate-limited bridge log; `rateKey == nil` always logs.
    private func dgRemoteLog(rateKey: String?, minInterval: CFTimeInterval = 0, _ line: @autoclosure () -> String) {
        if let key = rateKey, minInterval > 0 {
            let now = CACurrentMediaTime()
            if let last = remoteLogAt[key], now - last < minInterval { return }
            remoteLogAt[key] = now
        }
        dgLog("DGTOUCH " + line() + "\n")
    }

    /// H10: cancel and forget every active remote capture, notifying targets so a remote touch id or
    /// pressed/drag state cannot stay stuck across suspend or `clearStage`.
    private func dgDropRemoteTouches(reason: String) {
        guard !remoteTouches.isEmpty else { return }
        let active = remoteTouches
        remoteTouches.removeAll()
        remoteLogAt.removeAll()
        for (id, cap) in active.sorted(by: { $0.key < $1.key }) {
            let point = cap.target.convert(cap.lastStagePoint, from: stage)
            (cap.target as? DGRemoteTouchable)?.dgRemoteTouchEnded(id: id, point: point, cancelled: true)
            dgLog("DGTOUCH bridge drop id=\(id) target=\(dgDescribeView(cap.target)) moves=\(cap.moves) reason=\(reason)\n")
        }
    }

    /// Deliver a pointer event from the live viewer. Coordinates are normalized to the 1920x1080 stage.
    /// H10: rate-limited `DGTOUCH` logs record hit/target/cancel/drop; behavior is unchanged except a
    /// stale id (new "began" without a matching end) cancels the old capture instead of blocking.
    func dgRemoteTouch(phase: String, id: Int, nx: Double, ny: Double) {
        // G14: a backgrounded/inactive/interrupted app takes no pointer input (the game is frozen).
        guard !PlatformLifecycle.shared.suspended else {
            dgRemoteLog(rateKey: "suspended", minInterval: 1.0,
                        "bridge dropped phase=\(phase) id=\(id) reason=suspended")
            return
        }
        let cx = CGFloat(min(1.0, max(0.0, nx))) * 1920.0
        let cy = CGFloat(min(1.0, max(0.0, ny))) * 1080.0
        let sp = CGPoint(x: cx, y: cy)
        let pt = "at=(\(Int(cx.rounded())),\(Int(cy.rounded())))"
        if phase == "began" || phase == "moved" {
            DGTouchPointer.shared.noteRemoteTouch(stagePoint: sp, in: stage)
        }
        switch phase {
        case "began":
            if let old = remoteTouches.removeValue(forKey: id) {
                let oldPoint = old.target.convert(old.lastStagePoint, from: stage)
                (old.target as? DGRemoteTouchable)?.dgRemoteTouchEnded(id: id, point: oldPoint, cancelled: true)
                dgLog("DGTOUCH bridge began id=\(id) \(pt) stale target=\(dgDescribeView(old.target)) moves=\(old.moves) -> cancelled\n")
            }
            guard let hit = stage.hitTest(sp, with: nil) else {
                dgLog("DGTOUCH bridge began id=\(id) \(pt) hit=nil dropped\n")
                return
            }
            var v: UIView? = hit
            while let cur = v {
                if let t = cur as? DGRemoteTouchable {
                    remoteTouches[id] = RemoteCapture(target: cur, lastStagePoint: sp)
                    remoteLogAt.removeValue(forKey: "moves-\(id)")
                    dgLog("DGTOUCH bridge began id=\(id) \(pt) hit=\(dgDescribeView(hit)) target=\(dgDescribeView(cur))\n")
                    t.dgRemoteTouchBegan(id: id, point: cur.convert(sp, from: stage))
                    return
                }
                v = cur.superview
            }
            dgLog("DGTOUCH bridge began id=\(id) \(pt) hit=\(dgDescribeView(hit)) target=none dropped\n")
        case "moved":
            guard var cap = remoteTouches[id], let t = cap.target as? DGRemoteTouchable else {
                remoteOrphanMoves += 1
                dgRemoteLog(rateKey: "orphan-\(id)", minInterval: 1.0,
                            "bridge moved id=\(id) \(pt) orphan total=\(remoteOrphanMoves) (no active began target)")
                return
            }
            cap.lastStagePoint = sp
            cap.moves += 1
            remoteTouches[id] = cap
            t.dgRemoteTouchMoved(id: id, point: cap.target.convert(sp, from: stage))
            // Drags arrive at pointer/60 Hz: log the first move and then at most once per 0.5 s.
            let now = CACurrentMediaTime()
            if let last = remoteLogAt["moves-\(id)"], now - last < 0.5 { return }
            remoteLogAt["moves-\(id)"] = now
            dgLog("DGTOUCH bridge moved id=\(id) \(pt) target=\(dgDescribeView(cap.target)) moves=\(cap.moves)\n")
        case "ended", "cancelled":
            guard let cap = remoteTouches.removeValue(forKey: id), let t = cap.target as? DGRemoteTouchable else {
                dgRemoteLog(rateKey: "orphanEnd-\(id)", minInterval: 0.5,
                            "bridge \(phase) id=\(id) \(pt) orphan (no active began target)")
                return
            }
            remoteLogAt.removeValue(forKey: "moves-\(id)")
            let local = cap.target.convert(sp, from: stage)
            let inside = cap.target.bounds.contains(local)
            dgLog("DGTOUCH bridge \(phase) id=\(id) \(pt) target=\(dgDescribeView(cap.target)) moves=\(cap.moves) inside=\(inside ? 1 : 0)\n")
            t.dgRemoteTouchEnded(id: id, point: local, cancelled: phase == "cancelled")
        default:
            dgRemoteLog(rateKey: "unknown-\(phase)", minInterval: 1.0,
                        "bridge unknown phase=\(phase) id=\(id) \(pt) dropped")
        }
    }

    /// JPEG snapshot of the 1920x1080 stage (used by the in-app control server for live frames).
    func snapshotJPEG(maxWidth: CGFloat = 1280, quality: CGFloat = 0.62) -> Data? {
        let b = stage.bounds
        guard b.width > 1, b.height > 1 else { return nil }
        let w = maxWidth
        let h = (maxWidth * b.height / b.width).rounded()
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1
        fmt.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: fmt)
        let img = renderer.image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            ctx.cgContext.saveGState()
            ctx.cgContext.scaleBy(x: w / b.width, y: h / b.height)
            stage.drawHierarchy(in: b, afterScreenUpdates: false)
            ctx.cgContext.restoreGState()
        }
        return img.jpegData(compressionQuality: quality)
    }

    func clearStage() {
        // G05: endings/credits are stage overlays owned by their directors (not `current`).
        EndingDirector.shared.reset()
        CreditsController.shared.cancelAll()
        dgDropRemoteTouches(reason: "clearStage")
        titleDialogue?.cancel()
        titleDialogue = nil
        (titleBG as? MovieView)?.pause()
        titleBG = nil
        titleTree = nil
        titleLocked = false
        titleAsking = false
        challengeChoice = nil
        diffVC = nil
        settings?.onClose = nil
        langTree = nil
        langChosen = 0
        langFam = nil
        bootTree = nil
        bootFam = nil
        bootMovie?.pause()
        bootMovie = nil
        bootPhase = 0
        runner?.cancel()
        runner = nil
        // G14: drop deferred screen work and the pause snapshot from the outgoing screen so a
        // later resume can never unpause a new runner or retain closures from the cleared screen.
        dgRunnerWasRunning = false
        dgDeferred.removeAll()
        comicHost = nil
        walkVC = nil
        walkGuide = nil
        barView = nil
        searchScene = nil
        selectGuide = nil
        handTree = nil
        settings = nil
        eventScene?.onEventFinished = nil
        eventScene?.cancel()
        eventScene = nil
        selectPicked = false
        current = nil
        battle = nil
        g06DebugHold.removeAll()
        screenToken += 1
        stage.subviews.forEach { $0.removeFromSuperview() }
    }

    func after(_ delay: Double, _ fn: @escaping () -> Void) {
        let tok = screenToken
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self = self, self.screenToken == tok else { return }
            // G14: while inactive/background/interrupted the flow timeline is held and flushed on resume.
            if PlatformLifecycle.shared.suspended {
                self.dgDeferred.append { [weak self] in
                    guard let self = self, self.screenToken == tok else { return }
                    fn()
                }
                return
            }
            fn()
        }
    }

    /// animated transition preserving screenToken guard
    func animate(_ duration: Double, _ animations: @escaping () -> Void, then: @escaping () -> Void) {
        let tok = screenToken
        if PlatformLifecycle.shared.suspended {
            dgDeferred.append { [weak self] in
                guard let self = self, self.screenToken == tok else { return }
                self.animate(duration, animations, then: then)
            }
            return
        }
        UIView.animate(withDuration: duration, animations: animations) { _ in
            guard self.screenToken == tok else { return }
            if PlatformLifecycle.shared.suspended {
                self.dgDeferred.append { [weak self] in
                    guard let self = self, self.screenToken == tok else { return }
                    then()
                }
                return
            }
            then()
        }
    }

    @discardableResult
    func addBG(_ asset: String, dim: CGFloat = 0, fill: Bool = true) -> UIImageView {
        let iv = UIImageView(image: Res.shared.image(asset: asset))
        iv.frame = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        iv.contentMode = fill ? .scaleAspectFill : .scaleAspectFit
        iv.backgroundColor = .black
        iv.clipsToBounds = true
        stage.addSubview(iv)
        if dim > 0 {
            let d = UIView(frame: iv.frame)
            d.backgroundColor = UIColor(white: 0, alpha: dim)
            d.isUserInteractionEnabled = false
            stage.addSubview(d)
        }
        return iv
    }

    func toast(_ msg: String) {
        let l = UILabel(frame: CGRect(x: 560, y: 960, width: 800, height: 64))
        l.text = msg
        l.textAlignment = .center
        l.font = FontBook.shared.font(path: "Font_Main", size: 30)
        l.textColor = .white
        l.backgroundColor = UIColor(white: 0, alpha: 0.7)
        l.layer.cornerRadius = 12
        l.clipsToBounds = true
        l.tag = 9991
        stage.viewWithTag(9991)?.removeFromSuperview()
        stage.addSubview(l)
        l.alpha = 1
        UIView.animate(withDuration: 0.4, delay: 1.4, options: []) { l.alpha = 0 } completion: { _ in l.removeFromSuperview() }
    }

    // MARK: Title

    /// Original title background: WB_Title's `Movie` brush plays Event/T_PRERENDER_TITLE (1920x1080, 30 fps, looped).
    @discardableResult
    func addTitleBG() -> UIView? {
        if let mv = MovieView(movie: "Event/T_PRERENDER_TITLE", loop: true) {
            mv.frame = stage.bounds
            mv.setAspectFill(true)
            stage.addSubview(mv)
            mv.play()
            return mv
        }
        if let mv = FrameMovieView(prefix: "frames_title_", fps: 5, loop: true) {
            mv.frame = stage.bounds
            stage.addSubview(mv)
            return mv
        }
        if let still = Res.shared.frames(prefix: "frames_title_").first {
            let iv = UIImageView(image: still)
            iv.frame = stage.bounds; iv.contentMode = .scaleAspectFill; iv.clipsToBounds = true
            stage.addSubview(iv)
            return iv
        }
        return nil
    }

    // G11: Title / Difficulty / Continue / TitleLine / StartGame / Exit live in FrontEnd.swift (ports of UDGTitle, UDGDifficulty, UDGDialogue).

    // MARK: Intro - door card

    func startIntro() {
        showDoorCard()
    }

    func showDoorCard() {
        clearStage()
        stage.backgroundColor = .black
        // Original title StartGame: plays Event/T_PRERENDER_DOOR_OPEN (1920x1080, 30 fps, 3.0 s) while the quote line speaks.
        var doorMovie: MovieView? = nil
        if let mv = MovieView(movie: "Event/T_PRERENDER_DOOR_OPEN", loop: false) {
            mv.frame = stage.bounds
            mv.setAspectFill(true)
            mv.backgroundColor = .black
            stage.addSubview(mv)
            mv.play()
            doorMovie = mv
        } else if let bg = FrameMovieView(prefix: "frames_door_", fps: 2.2, loop: false) {
            bg.frame = stage.bounds
            bg.backgroundColor = .black
            bg.aspectFill = true
            stage.addSubview(bg)
        } else if let still = Res.shared.frames(prefix: "frames_door_").first {
            let iv = UIImageView(image: still); iv.frame = stage.bounds; iv.contentMode = .scaleAspectFill; iv.clipsToBounds = true
            stage.addSubview(iv)
        }
        let text = StoryText(frame: CGRect(x: 230, y: 140, width: 1460, height: 130))
        text.lines = [sysT("SYS_NEWGAME_000")]
        text.fontSize = 32
        text.italic = true
        text.instant = dgFast
        stage.addSubview(text)
        let catcher = TouchCatcher(frame: stage.bounds)
        stage.addSubview(catcher)
        var left = false
        let leave: () -> Void = { [weak self] in
            guard let self = self, !left else { return }
            left = true
            self.runner?.cancel()
            let black = UIView(frame: self.stage.bounds)
            black.backgroundColor = .black
            black.alpha = 0
            self.stage.addSubview(black)
            self.animate(0.75, { black.alpha = 1 }, then: { [weak self] in self?.showComicOpen() })
        }
        doorMovie?.onEnded = { leave() }
        // Original schedules the next scene 3.05 s after the door starts, independent of dialogue speed.
        after(3.05) { leave() }
        let dr = DialogueRunner(text: text, lines: [[sysT("SYS_NEWGAME_000")]], cps: 18, autoDelay: 2.4, autoAdvance: true)
        dr.onFinish = { leave() }
        runner = dr
        catcher.onTap = { [weak self] _ in
            guard let self = self else { return }
            if let r = self.runner, !r.finished { r.tap() } else { leave() }
        }
        dr.start()
    }

    // MARK: Comic helpers

    struct ComicPic {
        let asset: String
        let scale: CGFloat
        let dy: CGFloat
        var rect: CGRect {
            let w = 1920 * scale, h = 1080 * scale
            return CGRect(x: 960 - w / 2, y: 540 + dy - h / 2, width: w, height: h)
        }
        static let standard = ComicPic(asset: "", scale: 0.86, dy: 0)
        static let full095 = ComicPic(asset: "t_event_000_095", scale: 1.0, dy: 52)
    }

    func makeComicTree() -> WBTreeView? {
        guard let def = WBStore.shared.screen("WB_ComicEvent") else { return nil }
        let tree = WBTreeView(screen: def)
        tree.frame = stage.bounds
        for n in ["BK", "Image", "ImageFull", "KeyLayer", "OverlayImage", "DialogueShadow", "WB_MainGame_DialogueText", "SkipConfirmDim"] {
            tree.show(n, false)
        }
        return tree
    }

    func skipHitRect(_ tree: WBTreeView) -> CGRect {
        if let sv = tree.find("SkipButton") {
            let r = sv.convert(sv.bounds, to: stage)
            if r.width > 20, r.height > 10 { return r.insetBy(dx: -24, dy: -24) }
        }
        return CGRect(x: 1480, y: 810, width: 380, height: 150)
    }

    /// CS_EVENT_000_00 WaitConfirm / WB_ComicEvent SkipButton: open WB_Setting_Confirm
    /// (SkipConfirmMessage = UI/SYS_CONTINUE_EVE_SKIP_NORMAL), dim the comic with SkipConfirmDim,
    /// pause the dialogue; No (ResultIndex == 1) resumes, Yes cancels the comic and enters the match.
    func confirmSkip() {
        runner?.pause()
        comicHost?.tree.setVis(nil, "SkipConfirmDim", 3)
        // DGScript.cpp:429 confirms the skip prompt with UI/SYS_CONTINUE_EVE_SKIP_NORMAL.
        var msg = TextDB.shared.text(table: "UI", key: "SYS_CONTINUE_EVE_SKIP_NORMAL")
        if msg.isEmpty { msg = uiT("SYS_CONTINUE_EVE_SKIP") }
        presentConfirm(message: msg, onYes: { [weak self] in
            self?.comicHost?.tree.setVis(nil, "SkipConfirmDim", 1)
            self?.runner?.cancel()
            self?.startMatch()
        }, onNo: { [weak self] in
            self?.comicHost?.tree.setVis(nil, "SkipConfirmDim", 1)
            self?.runner?.resume()
        })
    }

    final class ComicHost {
        let tree: WBTreeView
        let iv: UIImageView
        let text: StoryText
        let catcher: TouchCatcher
        init(tree: WBTreeView, iv: UIImageView, text: StoryText, catcher: TouchCatcher) {
            self.tree = tree; self.iv = iv; self.text = text; self.catcher = catcher
        }
    }

    func presentComic(image: String?, pic: ComicPic = .standard, fullBleed: Bool = false, textY: CGFloat? = nil, showSkip: Bool = true) -> ComicHost? {
        stage.backgroundColor = .black
        let iv = UIImageView()
        iv.contentMode = .scaleToFill
        iv.clipsToBounds = true
        iv.frame = pic.rect
        if let a = image { iv.image = Res.shared.image(asset: a) }
        iv.alpha = 0
        stage.addSubview(iv)
        guard let tree = makeComicTree() else { return nil }
        stage.addSubview(tree)
        current = tree
        // WB_ComicEvent anim FadeIn (.3 s, BK RenderOpacity 0 -> 1)
        tree.play("FadeIn")
        if !showSkip { tree.show("SkipButton", false) }
        let ty: CGFloat = textY ?? 160
        let rect = CGRect(x: 230, y: ty, width: 1460, height: 130)
        let text = StoryText(frame: rect)
        text.fontSize = 32
        text.lineSpacing = 0
        text.instant = dgFast
        stage.addSubview(text)
        let catcher = TouchCatcher(frame: stage.bounds)
        stage.addSubview(catcher)
        let host = ComicHost(tree: tree, iv: iv, text: text, catcher: catcher)
        comicHost = host
        return host
    }

    func wireComic(_ host: ComicHost, runner: DialogueRunner) {
        self.runner = runner
        host.catcher.onTap = { [weak self, weak host] p in
            guard let self = self, let host = host else { return }
            if self.skipHitRect(host.tree).contains(p) {
                self.confirmSkip()
            } else {
                self.runner?.tap()
            }
        }
    }

    func fadeOutComic(_ host: ComicHost, then: @escaping () -> Void) {
        runner?.cancel()
        runner = nil
        // WB_ComicEvent anim FadeOut (.3 s: Image / BK / ImageFull RenderOpacity -> 0) + dialogue fade.
        host.tree.play("FadeOut")
        animate(0.32, { host.iv.alpha = 0; host.text.alpha = 0 }) { then() }
    }

    // MARK: Intro - comic part 1 (T_EVENT_000_020 -> 040 -> 050 -> corridor)

    func showComicOpen(step: Int? = nil) {
        clearStage()
        guard let host = presentComic(image: "t_event_000_020") else { startMatch(); return }
        // CS_EVENT_000_00 lines 3,7-13: StopBGM(1); PlayBGM bgm010 (1/1), PlaySE ArtNext, PlayBGM bgm070 (2/1)
        AudioEngine.shared.stopBGM(fade: 1)
        AudioEngine.shared.scriptPlayBGM("bgm010", fadeIn: 1, fadeOut: 1)
        AudioEngine.shared.playSE("ArtNext")
        AudioEngine.shared.scriptPlayBGM("bgm070", fadeIn: 2, fadeOut: 1)
        animate(0.45, { host.iv.alpha = 1 }, then: {})
        let lines = [storySplit(evT("EVE_000_000")), storySplit(evT("EVE_000_010"))]
        // CS_EVENT_000_00 lines 15-16: Dialogue EVE_000_000 / EVE_000_010 (voices keyed by text key)
        let dr = DialogueRunner(text: host.text, lines: lines, autoDelay: 2.4, autoAdvance: true, voices: [["EVE_000_000"], ["EVE_000_010"]])
        dr.onFinish = { [weak self, weak host] in
            guard let self = self, let host = host else { return }
            self.fadeOutComic(host) { self.showComicKeys() }
        }
        wireComic(host, runner: dr)
        dr.start()
        if let s = step { dr.jump(to: min(s, lines.count - 1)) }
        // debug hooks (sim/dev only): DG_TESTSKIP opens the Skip confirm dialog, DG_TESTTAP=n replays n catcher taps
        let env = ProcessInfo.processInfo.environment
        if env["DG_TESTSKIP"] != nil { after(0.8) { [weak self] in self?.confirmSkip() } }
        if let n = env["DG_TESTTAP"].flatMap({ Int($0) }) {
            for i in 0..<n { after(1.0 + Double(i) * 0.7) { [weak host] in host?.catcher.onTap?(CGPoint(x: 300, y: 300)) } }
        }
    }

    func showComicKeys(step: Int? = nil) {
        clearStage()
        guard let host = presentComic(image: "t_event_000_040") else { startMatch(); return }
        animate(0.4, { host.iv.alpha = 1 }, then: {})
        // CS_EVENT_000_00 line 19: T_EVENT_000_040 shown -> PlaySE CloseBarDoor
        AudioEngine.shared.playSE("CloseBarDoor")
        let dr = DialogueRunner(text: host.text, lines: [], autoAdvance: false)
        wireComic(host, runner: dr)
        if step == 1 {
            host.iv.image = Res.shared.image(asset: "t_event_000_050")
            host.iv.alpha = 1
            // CS_EVENT_000_00 lines 24-25: T_EVENT_000_050 -> ArtNext + JustLocked
            AudioEngine.shared.playSE("ArtNext")
            AudioEngine.shared.playSE("JustLocked")
            after(1.0) { [weak self, weak host] in
                guard let self = self, let host = host else { return }
                self.fadeOutComic(host) { self.showWalkOpening() }
            }
            return
        }
        // 040 holds 1.8s, then crossfades to 050, holds 2.2s, then the first-person opening walk (CS_EVENT_000_00 after CS_Comic_Exit)
        after(1.8) { [weak self, weak host] in
            guard let self = self, let host = host else { return }
            UIView.transition(with: host.iv, duration: 0.4, options: .transitionCrossDissolve, animations: {
                host.iv.image = Res.shared.image(asset: "t_event_000_050")
            })
            // CS_EVENT_000_00 lines 23-25: T_EVENT_000_050 -> PlaySE ArtNext, PlaySE JustLocked
            AudioEngine.shared.playSE("ArtNext")
            AudioEngine.shared.playSE("JustLocked")
            self.after(2.4) { [weak self, weak host] in
                guard let self = self, let host = host else { return }
                self.fadeOutComic(host) { self.showWalkOpening() }
            }
        }
        host.catcher.onTap = { [weak self, weak host] p in
            guard let self = self, let host = host else { return }
            if self.skipHitRect(host.tree).contains(p) { self.confirmSkip() }
            else if host.iv.image === Res.shared.image(asset: "t_event_000_050") {
                // second tap during hold: advance
            }
        }
    }

    // MARK: Intro - first-person opening walk (CS_EVENT_000_00) -> CS_EVENT_000_01 bar scene

    /// CS_EVENT_000_00 lines 28-46: Event000 lights/fog, opening HUD (menu glyph only), Fam at the bar,
    /// "This way." (EVE_000_020), Move guide (WB_InteractInputButton), walker with original ADGWalker motion,
    /// WaitEvent box -> CS_EVENT_000_01 (fade out 0.5 -> MainGame lights + EVE_000_030/040 bar scene).
    func showWalkOpening(step: Int? = nil) {
        clearStage()
        stage.backgroundColor = .black
        let env = ProcessInfo.processInfo.environment
        guard let bar = makeBarView() else { showBarScene(); return }
        bar.eventMode = true // CS_EVENT_000_00: Event000 sublevel lights/fog
        bar.setDof(0) // first-person walk is sharp; DOF(Fstop 0.45) starts only in CS_EVENT_000_01
        if let e = env["DG_BAREXP"], let v = Float(e) { bar.exposureScale = v }

        // BP_BT0000_C_1 (MainGameFam) at (0,-200,0.1); billboard centre at eye height 170.1
        bar.setFamHome(SIMD3<Float>(0, -200, 170.1))
        bar.famVisible = env["DG_NOFAM"] == nil
        if let ws = env["DG_WAVESIZE"], let f = Float(ws) { bar.waveScale = f }
        if let wd = env["DG_WAVEDUR"], let f = Float(wd) { bar.waveDuration = f }
        applyDebugFamAnim(bar, defaultAnim: "DA_FamAnim_Idle_A_00", loop: true)

        // walker: OP_EnterBar spawn (539.6, 17.7, 95) yaw -160, original capsule 34/90, eye +90, speed 280, accel 2048
        let walk = BarWalkController(bar: bar)
        walk.grid = WalkGrid.load()
        // v1.2 settings: DGScript.cpp:552 walking FOV = clamp(SearchFOV,70,110) (default 80);
        // DGSearch.cpp:72 MaxWalkSpeed = 280 * clamp(SearchSpeed,50,130)/100 * W->Speed (default 100).
        let st = Settings.shared
        walk.fovX = env["DG_WALKFOV"].flatMap { Float($0) } ?? st.searchFOV
        walk.speedMul = env["DG_WALKSPEED"].flatMap { Float($0) } ?? st.searchSpeedScale
        dgLog("Walk: settings fov=\(walk.fovX) speedMul=\(walk.speedMul) lookSens=\(st.lookSensitivityFactor) invert=\(st.lookInvertFactor) specialEffect=\(st.specialEffect ? 1 : 0)\n")
        walk.autoMode = Int(env["DG_WALKAUTO"] ?? "0") ?? 0
        if let cs = env["DG_WALKPOS"] {
            let p = cs.split(separator: ",").compactMap { Float($0) }
            if p.count >= 2 {
                walk.setPose(x: p[0], y: p[1], yaw: p.count > 2 ? p[2] : -160, pitch: p.count > 3 ? p[3] : 0)
            }
        }
        if let lk = env["DG_WALKLOOK"] {
            let p = lk.split(separator: ",").compactMap { Float($0) }
            if p.count >= 2 {
                let y0 = walk.yaw, p0 = walk.pitch
                walk.applyLook(dx: p[0], dy: p[1])
                dgLog("Walk: looktest dx=\(p[0]) dy=\(p[1]) yaw \(y0)->\(walk.yaw) pitch \(p0)->\(walk.pitch)\n")
            }
        }
        walk.applyCamera()

        // top-center subtitle "This way." (EVE_000_020, auto dialogue)
        let text = StoryText(frame: CGRect(x: 230, y: 6, width: 1460, height: 110))
        text.fontSize = 32
        text.instant = dgFast
        stage.addSubview(text)

        // Move guide: original WB_InteractInputButton (overlay bottom-center, daialgue_0316 brush), text SYS_05BTN_MOV_000
        var guide: WBTreeView? = nil
        if ProcessInfo.processInfo.environment["DG_NOGUIDE"] == nil, let def = WBStore.shared.screen("WB_InteractInputButton") {
            let g = WBTreeView(screen: def)
            g.frame = stage.bounds
            g.isUserInteractionEnabled = false
            g.setText("TextBlock_55", uiT("SYS_05BTN_MOV_000"))
            // DGSearch.cpp:434 ShowInputGuide: Gl->Action = 4; Gl->Refresh() -> Glyph(4) = "WASD"
            // (the widget asset ships with Action = 3, which only matches by coincidence in this port).
            g.setProp("KeyGlyph", "Action", 4)
            g.show("Overlay_31", false)
            stage.addSubview(g)
            guide = g
            walkGuide = g
        }

        // opening HUD: only the ESC/menu glyph (CS: ShowMainGameHud with bOpening hides round/rule counters)
        let hud = MenuGlyphView(frame: CGRect(x: 36, y: 26, width: 150, height: 60))
        hud.isUserInteractionEnabled = false
        stage.addSubview(hud)

        // touch controls overlay (DGTouch: left 42% virtual stick, right drag look, top-right menu, short tap)
        stage.addSubview(walk)
        walkVC = walk
        walk.start()

        walk.onMoved = { [weak guide, weak self] in
            guard let guide = guide else { return }
            self?.walkGuide = nil
            guide.play("FadeOut", done: { [weak guide] in guide?.removeFromSuperview() })
        }
        var left = false
        walk.onReach = { [weak self, weak walk] in
            guard let self = self, !left else { return }
            left = true
            walk?.enabled = false
            self.walkGuide?.removeFromSuperview()
            self.walkGuide = nil
            dgLog("Walk: WaitEvent fired -> CS_EVENT_000_01\n")
            // CS_EVENT_000_01 line 0: FadeOut 0.5, then the MainGame-lit bar scene (EVE_000_030/040)
            let black = UIView(frame: self.stage.bounds)
            black.backgroundColor = .black
            black.alpha = 0
            self.stage.addSubview(black)
            self.animate(0.5, { black.alpha = 1 }, then: { [weak self] in self?.showBarScene() })
        }
        // G14: FDGTouch Up tap -> ADGWalker::Key LeftMouseButton -> Examine(At); Menu job -> HandleKey(Tab).
        // The walk scene has no examine object and no WB_GameMenu overlay in this port yet: log + disclose.
        walk.onTap = { [weak self] p in
            guard let self = self, self.walkVC === walk else { return }
            dgLog("Walk: tap at=(\(Int(p.x)),\(Int(p.y))) (Examine hook; no examine spot in walk scene)\n")
        }
        walk.onMenuTap = { [weak self] p in
            guard let self = self, self.walkVC === walk else { return }
            dgLog("Walk: menu corner tap at=(\(Int(p.x)),\(Int(p.y))) (Tab/WB_GameMenu not part of walk scene)\n")
        }

        // CS line 34: FadeIn 0.3, Wait 0.5, SpawnActor BP_Event000_FamWave, Dialogue EVE_000_020 (Auto), Wait 1.0, Dialogue "" (Auto),
        // EnablePlayerControl, ShowInputGuide("Move", HideOnMove)
        let blackIn = UIView(frame: stage.bounds)
        blackIn.backgroundColor = .black
        blackIn.isUserInteractionEnabled = false
        stage.addSubview(blackIn)
        blackIn.alpha = 1
        UIView.animate(withDuration: 0.3, animations: { blackIn.alpha = 0 }, completion: { _ in blackIn.removeFromSuperview() })
        dgLog("Walk: start pos=(\(walk.pos.x),\(walk.pos.y)) yaw=\(walk.yaw)\n")
        after(0.8) { [weak self, weak walk, weak bar] in
            guard let self = self, let walk = walk, self.walkVC === walk else { return }
            // CS line 34: after FadeIn 0.3 + Wait 0.5 -> SpawnActor BP_Event000_FamWave (2 s flipbook)
            bar?.spawnWave()
            text.storyLines = storySplit(evT("EVE_000_020"))
            // CS_EVENT_000_00 line 37: Dialogue EVE_000_020 (Auto) -> Voice_EVE_000_020
            AudioEngine.shared.playVoice("EVE_000_020")
            text.startTyping(cps: 14) { [weak self, weak text] in
                guard let self = self, let text = text else { return }
                self.after(1.0) { [weak self, weak walk, weak text] in
                    guard let self = self, let walk = walk, self.walkVC === walk else { return }
                    text?.stop()
                    text?.storyLines = []
                    self.after(1.0) { [weak self, weak walk] in
                        guard let self = self, let walk = walk, self.walkVC === walk else { return }
                        walk.enabled = true
                        if let g = guide {
                            g.show("Overlay_31", true)
                            g.play("FadeIn")
                        }
                        dgLog("Walk: control enabled\n")
                    }
                }
            }
        }
    }

    func showCorridorMovie() {
        clearStage()
        stage.backgroundColor = .black
        var movie: MovieView? = nil
        if let mv = MovieView(movie: "Event/T_PRERENDER_PUKEY_CORRIDO", loop: true) {
            mv.frame = stage.bounds
            mv.setAspectFill(true)
            stage.addSubview(mv)
            mv.play()
            movie = mv
        }
        if movie == nil {
            // fallback until the original movie is extracted
            if let mv = FrameMovieView(prefix: "frames2_T_PRERENDER_CORRIDO_", fps: 5, loop: true) {
                mv.frame = stage.bounds
                mv.dim = 0.12
                stage.addSubview(mv)
            }
        }
        let hud = MenuGlyphView(frame: CGRect(x: 36, y: 26, width: 150, height: 60))
        stage.addSubview(hud)
        // Reference dialogue frames (r_056/r_062): text block sits upper-left of centre, left-aligned
        let text = StoryText(frame: CGRect(x: 605, y: 35, width: 1100, height: 130))
        text.fontSize = 32
        text.leftAlign = true
        text.instant = dgFast
        stage.addSubview(text)
        let catcher = TouchCatcher(frame: stage.bounds)
        stage.addSubview(catcher)
        let dr = DialogueRunner(text: text, lines: [storySplit(evT("EVE_000_020"))], cps: 14, autoDelay: 2.2, autoAdvance: true, voices: [["EVE_000_020"]])
        dr.onFinish = { [weak self] in self?.fadeToBar() }
        runner = dr
        after(0.8) { dr.start() }
        var leaving = false
        let leave: () -> Void = { [weak self] in
            guard let self = self, !leaving else { return }
            leaving = true
            self.fadeToBar()
        }
        catcher.onTap = { [weak self] _ in
            guard let self = self else { return }
            if let r = self.runner, !r.finished { r.tap() } else { leave() }
        }
        after(7.5) { leave() }
    }

    private func fadeToBar() {
        let black = UIView(frame: stage.bounds)
        black.backgroundColor = .black
        black.alpha = 0
        stage.addSubview(black)
        runner?.cancel()
        animate(0.5, { black.alpha = 1 }, then: { [weak self] in self?.showBarScene() })
    }

    // MARK: Intro - real 3D bar scene (original assets: Event lights, fog, post process)

    private func makeBarView() -> BarStageView? {
        guard let bar = BarStageView.make() else { return nil }
        bar.frame = stage.bounds
        bar.eventMode = false // MainGame sublevel (Event000 lights/scene off)
        applyBarDebug(bar)
        stage.addSubview(bar)
        current = bar
        return bar
    }

    private func applyBarDebug(_ bar: BarStageView) {
        let env = ProcessInfo.processInfo.environment
        if let cs = env["DG_CAM"] {
            let p = cs.split(separator: ",").compactMap { Float($0) }
            if p.count >= 3 {
                bar.setRig(baseUE: SIMD3<Float>(p[0], p[1], p[2]), yaw: p.count > 4 ? p[4] : -90, pitch: p.count > 3 ? p[3] : 0, fov: p.count > 5 ? p[5] : 69)
            }
        }
        if let cs = env["DG_FAMHOME"] {
            let p = cs.split(separator: ",").compactMap { Float($0) }
            if p.count >= 3 { bar.setFamHome(SIMD3<Float>(p[0], p[1], p[2])) }
        }
        if let cs = env["DG_BAROFF"] {
            let p = cs.split(separator: ",").compactMap { Float($0) }
            if p.count >= 3 { bar.setCamera(off: SIMD3<Float>(p[0], p[1], p[2]), duration: 0) }
        }
        if let e = env["DG_BAREXP"], let v = Float(e) { bar.exposureScale = v }
        if env["DG_NOFAM"] != nil { bar.famVisible = false }
    }

    private func applyDebugFamAnim(_ bar: BarStageView, defaultAnim: String, loop: Bool) {
        let env = ProcessInfo.processInfo.environment
        if let m = env["DG_FAMANIM"] {
            if let info = FamAnimDB.shared.anim(m) {
                bar.setFamMove(off: info.off, slide: info.slide, near: info.near)
                bar.playFamResolved(m, loop: env["DG_FAMLOOP"] != nil ? env["DG_FAMLOOP"] != "0" : info.loop)
            } else if let hit = FamAnimDB.shared.animByMovieSuffix(m) {
                bar.setFamMove(off: hit.1.off, slide: hit.1.slide, near: hit.1.near)
                bar.playFamResolved(hit.0, loop: hit.1.loop)
            } else {
                bar.playFamResolved(defaultAnim, loop: loop)
            }
        } else {
            bar.playFamResolved(defaultAnim, loop: loop)
        }
    }

    /// PlayFamAnim(What): resolve Bacchus.Anim.Fam.MainGame.* through FamAnim.json's choose table (C++ ChooseFam),
    /// then play the mapped movie and apply its off/slide/near movement.
    private func playFamScript(_ what: String, bar: BarStageView) {
        let env = ProcessInfo.processInfo.environment
        if let m = env["DG_FAMANIM"] {
            // debug override used while tuning framing
            bar.setFamMove(off: nil, slide: nil, near: nil)
            if let info = FamAnimDB.shared.anim(m) {
                bar.setFamMove(off: info.off, slide: info.slide, near: info.near)
                bar.playFamResolved(m, loop: env["DG_FAMLOOP"] != nil ? env["DG_FAMLOOP"] != "0" : info.loop)
                return
            } else if let hit = FamAnimDB.shared.animByMovieSuffix(m) {
                bar.setFamMove(off: hit.1.off, slide: hit.1.slide, near: hit.1.near)
                bar.playFamResolved(hit.0, loop: env["DG_FAMLOOP"] != nil ? env["DG_FAMLOOP"] != "0" : hit.1.loop)
                return
            }
        }
        let pre = "Bacchus.Anim.Fam.MainGame."
        var key = what
        if what.hasPrefix(pre) {
            let m = String(what.dropFirst(pre.count))
            key = FamAnimDB.shared.choose(m, level: level) ?? ""
        }
        guard let info = FamAnimDB.shared.anim(key) else {
            dgLog("Flow: no Fam anim for \(what) -> '\(key)'\n")
            return
        }
        bar.setFamMove(off: info.off, slide: info.slide, near: info.near)
        bar.playFamResolved(key, loop: info.loop)
        dgLog("Flow: PlayFam \(what) -> \(key) movie=\(info.movie ?? "?") loop=\(info.loop)\n")
    }

    // G02 debug hook (DG_SCREEN=search): host the standalone Search scene
    // (SearchSceneController + SearchStageView) in the StageVC stage. G03 owns the
    // search rules/dialogue integration; this only makes the scene reachable for
    // simulator verification. DG_STEP selects the place (0=bar, 1=restroom, 2=famRoom).
    func showSearchScene(step: Int? = nil) {
        clearStage()
        stage.backgroundColor = .black
        let sc = SearchSceneController.make(frame: stage.bounds)
        searchScene = sc
        stage.addSubview(sc)
        sc.frame = stage.bounds
        let places = SearchPlace.allCases
        var placeIdx: Int = 0
        if let s = step, s >= 0, s < places.count {
            placeIdx = s
        } else if let s = ProcessInfo.processInfo.environment["DG_STEP"], let v = Int(s), v >= 0, v < places.count {
            placeIdx = v
        }
        sc.startSearch(place: places[placeIdx], state: SearchPropState())
        // The original keeps bControl=false during search setup (SearchSetup); enable player
        // control for the debug hook unless DG_SEARCHNOCTRL is set.
        if ProcessInfo.processInfo.environment["DG_SEARCHNOCTRL"] == nil {
            sc.setControlEnabled(true)
        }
        dgLog("Flow: search scene place=\(places[placeIdx].rawValue)\n")
    }

    func showBarScene(step: Int? = nil) {
        clearStage()
        stage.backgroundColor = .black
        let bar = makeBarView()
        barView = bar
        if let bar = bar {
            // CS_EVENT_000_01 lines 8-15: MainGame light/fog on -> PlaySE LightOn, PlaySE SitDown
            AudioEngine.shared.playSE("LightOn")
            AudioEngine.shared.playSE("SitDown")
            // CS_EVENT_000_01: SetCameraOffset(X=100, Y=-55, Z=25) then DOF(Fstop 0.45), FadeIn 0.5
            if ProcessInfo.processInfo.environment["DG_BAROFF"] == nil {
                bar.setCamera(off: SIMD3<Float>(100, -55, 25), duration: 0)
            }
            applyDebugFamAnim(bar, defaultAnim: "DA_FamAnim_STANDBY_A_TYPEA_02", loop: true)
        }
        // Reference dialogue frames (r_056/r_062): text block sits upper-left of centre, left-aligned
        let text = StoryText(frame: CGRect(x: 605, y: 35, width: 1100, height: 130))
        text.fontSize = 32
        text.leftAlign = true
        text.instant = dgFast
        stage.addSubview(text)
        let catcher = TouchCatcher(frame: stage.bounds)
        stage.addSubview(catcher)
        let lines = [storySplit(evT("EVE_000_030")), storySplit(evT("EVE_000_040"))]
        // CS_EVENT_000_01 lines 17,19: Dialogue EVE_000_030 / EVE_000_040
        let dr = DialogueRunner(text: text, lines: lines, cps: 22, autoDelay: 2.3, autoAdvance: true, voices: [["EVE_000_030"], ["EVE_000_040"]])
        dr.onFinish = { [weak self, weak bar] in
            guard let self = self, let bar = bar else { return }
            self.enterSelectStage(bar, catcher: catcher, text: text, step: step)
        }
        runner = dr
        catcher.onTap = { [weak self] _ in self?.runner?.tap() }
        if let s = step {
            if s >= 2 {
                text.storyLines = lines[1]
                text.instant = true
                text.startTyping(cps: 22)
                runner = nil
                if let bar = bar { enterSelectStage(bar, catcher: catcher, text: text, step: s) }
            } else {
                dr.start()
                if s == 1 { dr.jump(to: 1) }
            }
        } else {
            dr.start()
        }
    }

    /// CS_EVENT_000_01 lines 20-27: SetVignette 1.25/.5, ResetCameraOffset, SetCameraOffset(20,0,-20)/.5,
    /// AddGlass(10), PlayFamAnim Cheers.1frame, ShowSelectGlassGuide, WaitSelectGlass(false).
    private func enterSelectStage(_ bar: BarStageView, catcher: TouchCatcher, text: StoryText, step: Int?) {
        runner = nil
        bar.setVignette(1.25, duration: 0.5)
        bar.setCamera(off: .zero, duration: 0)
        bar.setCamera(off: SIMD3<Float>(20, 0, -20), duration: 0.5)
        // PickGlass (DGMatch.cpp:366): bWallLoop = bView && !bCancel; WallT = 0 -> backlight panels pulse 1->.3->1
        bar.setWallGlowLoop(true)
        bar.spawnGlass(at: SIMD3<Float>(0, -142, 120.5))
        playFamScript("Bacchus.Anim.Fam.MainGame.Cheers.1frame", bar: bar)
        // Hud0->Show("SelectGlassGuide", true, HitTestInvisible) + Play("In")
        if let def = WBStore.shared.screen("WB_MainGame_SelectGlassGuide") {
            let g = WBTreeView(screen: def, rootSize: CGSize(width: 670, height: 90))
            g.frame = CGRect(x: 625, y: 910, width: 670, height: 90)
            g.isUserInteractionEnabled = false
            g.setText("TextBlock_Guide", uiT("SYS_BATTLE_GRASSCHOSEN"))
            g.show("Overlay_Root", true)
            stage.addSubview(g)
            g.play("In")
            selectGuide = g
        }
        selectPicked = false
        // WaitSelectGlass(false) -> PickGlass(..., bAuto:false): only the glass sprite is a pick spot
        catcher.onTap = { [weak self] p in
            guard let self = self, !self.selectPicked, let bar = self.barView else { return }
            if let r = bar.glassHitRect(in: self.stage.bounds.size), r.contains(p) {
                self.pickGlass(bar, catcher: catcher, text: text, step: step)
            }
        }
        dgLog("Flow: select stage glass=\(bar.glassActive)\n")
        if let s = step, s >= 3 {
            after(0.6) { [weak self, weak bar] in
                guard let self = self, let bar = bar, !self.selectPicked else { return }
                self.pickGlass(bar, catcher: catcher, text: text, step: s)
            }
        }
    }

    /// PickGlass/guide Out (lines 27-31), then line 32 starts the post-select hand/scene sequence.
    private func pickGlass(_ bar: BarStageView, catcher: TouchCatcher, text: StoryText, step: Int?) {
        guard !selectPicked else { return }
        selectPicked = true
        // DGMatch.cpp:368: bWallLoop = false after PickGlass resolves -> backlight returns to steady K = 1
        bar.setWallGlowLoop(false)
        dgLog("Flow: glass picked (SE SelectGlass)\n")
        AudioEngine.shared.playSE("SelectGlass") // CS_EVENT_000_01 PickGlass line 28
        selectGuide?.play("Out") // PickGlass: Gd->Play("Out")
        bar.setVignette(0, duration: 0.5) // 29 ResetVignette .5
        after(0.16) { [weak self] in // 28 HideSelectGlassGuide (Out) finishes
            self?.selectGuide?.removeFromSuperview()
            self?.selectGuide = nil
        }
        after(0.3) { [weak self, weak bar] in // 30 Wait .3 -> 31 RemoveAllGlasses -> 32 PlayPlayerAnim
            guard let self = self, let bar = bar else { return }
            bar.removeGlasses()
            self.startPostSelect(bar, catcher: catcher, text: text, step: step)
        }
    }

    private func handOverlay() -> WBTreeView? {
        if let h = handTree { return h }
        guard let node = WBStore.shared.component("WB_PlayerAnimation") else { return nil }
        let h = WBTreeView(component: node)
        h.frame = stage.bounds
        h.isUserInteractionEnabled = false
        stage.addSubview(h)
        handTree = h
        return h
    }

    /// PlayPlayerAnim: strip T2DArray_ prefix, change hand anim, Rate = MaxFrame <= 1 ? 0 : 1 (holds first frame).
    private func playPlayerAnim(_ name: String, maxFrame: Float) {
        guard let h = handOverlay() else { dgLog("Flow: no WB_PlayerAnimation component\n"); return }
        let rate: CGFloat = maxFrame <= 1 ? 0 : 1
        h.handChange("Overlay_26", name, loop: false, rate: rate)
        dgLog("Flow: PlayPlayerAnim \(name) maxFrame=\(maxFrame) rate=\(rate)\n")
    }

    /// CS_EVENT_000_01 lines 32-35: Cheer frame held, camera back to (0,0,0), dialogue EVE_000_050.
    private func startPostSelect(_ bar: BarStageView, catcher: TouchCatcher, text: StoryText, step: Int?) {
        playPlayerAnim("Player_Cheer", maxFrame: 1.0)
        after(0.3) { [weak self, weak bar] in
            guard let self = self, let bar = bar else { return }
            bar.setCamera(off: .zero, duration: 0.2)
            // CS_EVENT_000_01 line 35: Dialogue EVE_000_050
            let dr = DialogueRunner(text: text, lines: [storySplit(evT("EVE_000_050"))], cps: 16, autoDelay: 1.6, autoAdvance: true, voices: [["EVE_000_050"]])
            self.runner = dr
            catcher.onTap = { [weak self] _ in self?.runner?.tap() }
            dr.onFinish = { [weak self, weak bar] in
                guard let self = self, let bar = bar else { return }
                self.postSelectCheers(bar, catcher: catcher, text: text, step: step)
            }
            dr.start()
            dgLog("Flow: post-select dialogue EVE_000_050\n")
            if let s = step, s >= 4 {
                // simulator capture timeline: skip the dialogue wait so cheer/drink can be shot deterministically
                self.after(0.45) { [weak self, weak bar] in
                    guard let self = self, let bar = bar else { return }
                    self.runner?.cancel(); self.runner = nil
                    self.postSelectCheers(bar, catcher: catcher, text: text, step: s)
                }
            }
        }
    }

    /// CS_EVENT_000_01 lines 36-52: Achievement, Fam Cheers + Player_Cheer (24f), Fam Drink + Player_Drink (35f),
    /// Drinking SE / drunk effect, then CS_Comic_Enter.
    private func postSelectCheers(_ bar: BarStageView, catcher: TouchCatcher, text: StoryText, step: Int?) {
        dgLog("Flow: Achievement TROPHY_01 (logged)\n")
        playFamScript("Bacchus.Anim.Fam.MainGame.Cheers", bar: bar)
        after(0.1) { [weak self] in self?.playPlayerAnim("Player_Cheer", maxFrame: 24) }
        if let s = step, s == 4 { return } // simulator capture freeze on cheer
        after(1.8) { [weak self, weak bar] in
            guard let self = self, let bar = bar else { return }
            self.playFamScript("DA_FamAnim_Drink_Weak_A_00_NoVoice", bar: bar)
            // CS_EVENT_000_01 lines 46,51: PlaySE Drinking; SetBGMVolume 0.0 over 2.0 s
            AudioEngine.shared.playSE("Drinking")
            AudioEngine.shared.musicLevel(0, duration: 2)
            self.after(0.1) { [weak self] in self?.playPlayerAnim("Player_Drink", maxFrame: 35) }
            self.after(2.2) { [weak self] in
                guard let self = self else { return }
                dgLog("Flow: post-select done -> comic\n")
                if let s = step, s == 5 { return } // simulator capture freeze on drink
                self.enterComicFromBar()
            }
        }
    }

    private func enterComicFromBar() {
        let black = UIView(frame: stage.bounds)
        black.backgroundColor = .black
        black.alpha = 0
        stage.addSubview(black)
        animate(0.3, { black.alpha = 1 }, then: { [weak self] in
            self?.after(0.4) { self?.showComicHome() }
        })
    }

    func showGlassCheersScene() { showBarScene(step: 4) }

    // MARK: Intro - comic part 2 (080 -> 095 movie -> 100 + choice -> 120 -> match)

    func showComicHome(step: Int? = nil) {
        clearStage()
        guard let host = presentComic(image: "t_event_000_080") else { startMatch(); return }
        AudioEngine.shared.playSE("PutGlass") // CS_EVENT_000_01 line 56: T_EVENT_000_080
        animate(0.45, { host.iv.alpha = 1 }, then: {})
        let dr = DialogueRunner(text: host.text, lines: [], autoAdvance: false)
        wireComic(host, runner: dr)
        let adv: () -> Void = { [weak self, weak host] in
            guard let self = self, let host = host else { return }
            self.fadeOutComic(host) { self.showLaughScene() }
        }
        host.catcher.onTap = { [weak self, weak host] p in
            guard let self = self, let host = host else { return }
            if self.skipHitRect(host.tree).contains(p) { self.confirmSkip() } else { adv() }
        }
        after(step == nil ? 2.6 : 0.3) { adv() }
    }

    func showLaughScene(step: Int? = nil) {
        clearStage()
        stage.backgroundColor = .black
        guard let host = presentComic(image: nil) else { startMatch(); return }
        // full-screen laugh movie: original clip aspect is 1920x870 (letterboxed inside 1080p)
        let movieRect = CGRect(x: 0, y: 105, width: 1920, height: 870)
        var movie: MovieView? = nil
        if let mv = MovieView(movie: "Event/T_EVENT_010_090", loop: true) {
            mv.frame = movieRect
            mv.backgroundColor = .black
            mv.setAspectFill(false)
            mv.alpha = 0
            stage.insertSubview(mv, belowSubview: host.iv)
            animate(0.45, { mv.alpha = 1 }, then: {})
            mv.play()
            movie = mv
        }
        if movie == nil {
            let mv = FrameMovieView(prefix: "frames2_T_EVENT_010_090_", fps: 7, loop: true)
            if let mv = mv {
                mv.frame = movieRect
                mv.backgroundColor = .black
                mv.aspectFill = false
                mv.alpha = 0
                stage.insertSubview(mv, belowSubview: host.iv)
                animate(0.45, { mv.alpha = 1 }, then: {})
            } else {
                host.iv.frame = ComicPic.full095.rect
                host.iv.image = Res.shared.image(asset: "t_event_000_095")
                host.iv.alpha = 1
            }
        }
        // CS_EVENT_000_01 lines 65-71: Dialogue EVE_000_060..080, PlayBGM bgm150_2, EVE_000_090..100
        let keys = ["EVE_000_060", "EVE_000_070", "EVE_000_080", "EVE_000_090", "EVE_000_100"]
        let lines = keys.map { storySplit(evT($0)) }
        let dr = DialogueRunner(text: host.text, lines: lines, cps: 24, autoDelay: 2.4, autoAdvance: true, voices: keys.map { [$0] })
        dr.onLineShown = { idx in
            // CS_EVENT_000_01 lines 68-69: after EVE_000_080, PlayBGM bgm150_2 (0/1) + SetBGMVolume 1.1
            if idx == 3 {
                AudioEngine.shared.scriptPlayBGM("bgm150_2", fadeIn: 0, fadeOut: 1)
                AudioEngine.shared.musicLevel(1, duration: 1)
            }
        }
        AudioEngine.shared.playSE("ArtNext") // CS_EVENT_000_01 line 63: PlayMovie EV010_090 transition
        dr.onFinish = { [weak self, weak host] in
            guard let self = self, let host = host else { return }
            self.fadeOutComic(host) { self.showComicTempt() }
        }
        wireComic(host, runner: dr)
        dr.start()
        if let s = step {
            if s >= 9 {
                host.text.instant = true
                dr.autoAdvanceOff()
                dr.jump(to: lines.count - 1)
            } else if s > 0 {
                dr.jump(to: min(s, lines.count - 1))
            }
        }
    }

    func showComicTempt(showChoice: Bool = false, step: Int? = nil) {
        clearStage()
        stage.backgroundColor = .black
        guard let host = presentComic(image: "t_event_000_100") else { startMatch(); return }
        AudioEngine.shared.playSE("ArtNext") // CS_EVENT_000_01 line 74: T_EVENT_000_100
        animate(0.45, { host.iv.alpha = 1 }, then: {})
        // CS_EVENT_000_01 line 76: Dialogue EVE_000_110
        let dr = DialogueRunner(text: host.text, lines: [storySplit(evT("EVE_000_110"))], cps: 24, autoDelay: 0, autoAdvance: false, voices: [["EVE_000_110"]])
        wireComic(host, runner: dr)
        dr.start()
        if showChoice {
            host.text.instant = true
            host.text.startTyping(cps: 24)
        }
        func presentChoice() {
            guard self.runner != nil else { return }
            let hands = makeChoiceHands()
            hands.alpha = 0
            self.stage.addSubview(hands)
            self.animate(0.35, { hands.alpha = 1 }, then: {})
            hands.onLeft = { [weak self, weak hands] in
                hands?.isUserInteractionEnabled = false
                self?.fadeOutComic(host) { self?.showFullCG(refuse: true) }
            }
            hands.onRight = { [weak self, weak hands] in
                hands?.isUserInteractionEnabled = false
                self?.fadeOutComic(host) { self?.showFullCG(refuse: false) }
            }
        }
        // wait until dialogue done then show choice
        if dgFast || showChoice {
            DispatchQueue.main.async { presentChoice() }
        } else {
            let tok = screenToken
            let poll = Timer(timeInterval: 0.15, repeats: true) { [weak self] t in
                guard let self = self, self.screenToken == tok else { t.invalidate(); return }
                // G14: don't present the next screen while the app is inactive/background/interrupted.
                if PlatformLifecycle.shared.suspended { return }
                if host.text.isDone { t.invalidate(); presentChoice() }
            }
            RunLoop.main.add(poll, forMode: .common)
        }
    }

    func makeChoiceHands() -> HandsOverlay {
        let h = HandsOverlay(frame: stage.bounds)
        h.left = HandSpec(title: evT("EVE_000_CHOISE_010"), pink: true, labelSize: 40, titleDy: -2)
        h.right = HandSpec(title: evT("EVE_000_CHOISE_000"), pink: false, labelSize: 40, titleDy: -2)
        h.leftHandRect = CGRect(x: -30, y: 575, width: 500, height: 751)
        h.rightHandRect = CGRect(x: 1450, y: 610, width: 500, height: 751)
        h.leftObiRect = CGRect(x: -14, y: 776, width: 486, height: 110)
        h.rightObiRect = CGRect(x: 1496, y: 812, width: 438, height: 108)
        return h
    }

    func showFullCG(refuse: Bool = true, step: Int? = nil) {
        clearStage()
        stage.backgroundColor = .black
        // full-bleed image behind ornate frame
        let iv = UIImageView(image: Res.shared.image(asset: "t_event_000_120"))
        iv.frame = stage.bounds
        iv.contentMode = .scaleToFill
        iv.clipsToBounds = true
        iv.alpha = 1
        stage.addSubview(iv)
        AudioEngine.shared.playSE("ArtNext") // CS_EVENT_000_01 line 81: T_EVENT_000120
        guard let tree = makeComicTree() else { startMatch(); return }
        stage.addSubview(tree)
        current = tree
        let text = StoryText(frame: CGRect(x: 230, y: 160, width: 1460, height: 130))
        text.fontSize = 32
        text.lineSpacing = 0
        text.instant = dgFast
        stage.addSubview(text)
        let catcher = TouchCatcher(frame: stage.bounds)
        stage.addSubview(catcher)
        // CS_EVENT_000_01 lines 85-90: Dialogue EVE_000_130 (refuse) / EVE_000_120 (accept), EVE_000_140, EVE_000_150
        let keys = refuse ? ["EVE_000_130", "EVE_000_140", "EVE_000_150"] : ["EVE_000_120", "EVE_000_140", "EVE_000_150"]
        let lines = keys.map { storySplit(evT($0)) }
        let dr = DialogueRunner(text: text, lines: lines, cps: 24, autoDelay: 2.5, autoAdvance: true, voices: keys.map { [$0] })
        dr.onFinish = { [weak self] in
            guard let self = self else { return }
            let black = UIView(frame: self.stage.bounds)
            black.backgroundColor = .black
            black.alpha = 0
            self.stage.addSubview(black)
            self.animate(0.6, { black.alpha = 1 }, then: {
                // CS_EVENT_000_01 lines 98-99: StopBGM(1) then StartMainGame -> match Music()
                AudioEngine.shared.eventBGMEnd(fadeOut: 1)
                self.startMatch()
            })
        }
        runner = dr
        let host = ComicHost(tree: tree, iv: iv, text: text, catcher: catcher)
        comicHost = host
        wireComic(host, runner: dr)
        dr.start()
        if let s = step {
            if s >= 5 {
                // show last line fully
                dr.autoAdvanceOff()
                text.instant = true
                dr.jump(to: lines.count - 1)
            } else if s > 0 {
                dr.jump(to: min(s, lines.count - 1))
            }
        }
    }

    // MARK: Match

    func startMatch(tutorial: Bool = true) {
        // UDGUI::Play (DGUI.cpp:293): !bNew -> LoadRun(bChallenge); if there is no run yet,
        // NewChallenge() when bChallenge else NewGame(Progress->Difficulty).
        if !runPrepared {
            if challengeRun {
                if !load_run(true) { native_new_challenge() }
            } else {
                if !load_run(false) { native_new_game(difficultyChosen) }
            }
            runPrepared = true
        }
        level = max(1, G.level)
        clearStage()
        stage.backgroundColor = .black
        let bv = BattleView(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080), difficulty: difficultyChosen, level: level)
        bv.showTutorialOnStart = tutorial
        // Growth over choice: New Game -> Title; retry -> next match (BattleView already reset the run for retry).
        bv.onExitToTitle = { [weak self] in self?.showTitle() }
        bv.onRematch = { [weak self] in self?.startMatch(tutorial: false) }
        // Next level / Search stand-in: the next match head applies level_advance when its condition is met.
        bv.onNextLevel = { [weak self] in self?.startMatch(tutorial: false) }
        // U14: Game menu Settings opens the real WB_Setting screen over the paused match.
        bv.onOpenSettings = { [weak self] in self?.openSettings() }
        // G04: post-match event/ending scripts run through EventScene over the battle stage
        // (preserveStage) so MatchUI still owns Growth/SearchSetup state transitions afterwards.
        bv.postMatchEvent = { [weak self] scripts, flags, then in
            guard let self = self else { return }
            self.presentEvents(scripts, flags: flags, preserveStage: true, then: then)
        }
        stage.addSubview(bv)
        battle = bv
        current = bv
    }

    // MARK: Event-script runtime (G04)

    /// Runs one `Scripts.json` root script through `EventScene` (`ScriptRuntime` + `ScriptHost`).
    /// Completion is reported through `dgEventFinished(eventId)` and the optional `onFinish` closure.
    /// `preserveStage: true` keeps the BattleView underneath (post-match scripts run before Growth).
    func presentEvent(_ script: String, eventId: String? = nil, args: [String: Double] = [:], flags: [String: Double] = [:], preserveStage: Bool = false, onFinish: ((String) -> Void)? = nil) {
        if !preserveStage {
            clearStage()
        } else {
            eventScene?.onEventFinished = nil
            eventScene?.cancel()
            eventScene = nil
        }
        let scene = EventScene(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        scene.onEventFinished = { [weak self, weak scene] id in
            guard let self = self, let scene = scene, self.eventScene === scene else { return }
            self.dgEventFinished(id)
            if preserveStage {
                scene.onEventFinished = nil
                scene.cancel()
                if self.eventScene === scene { self.eventScene = nil }
                if self.current === scene { self.current = self.battle }
            }
            if let fn = onFinish {
                fn(id)
            } else {
                self.afterEventScript(id)
            }
        }
        eventScene = scene
        stage.addSubview(scene)
        current = scene
        if !scene.run(script: script, eventId: eventId ?? script, args: args, flags: flags) {
            dgLog("StageVC: event script missing \(script)\n")
            // `ScriptRuntime.start` already fired the finish callbacks; keep the debug stage tidy.
            // If those callbacks did not replace/cancel this scene, remove it instead of leaving a
            // finished EventScene mounted on the stage with no owner.
            let stillMounted = scene.superview != nil
            if eventScene === scene { eventScene = nil }
            if current === scene { current = preserveStage ? battle : nil }
            if stillMounted {
                scene.onEventFinished = nil
                scene.cancel()
            }
        }
    }

    /// Runs `scripts` in order through `presentEvent`, then calls `then` (post-match routing).
    func presentEvents(_ scripts: [String], flags: [String: Double] = [:], preserveStage: Bool = false, then: @escaping () -> Void) {
        guard !scripts.isEmpty else { then(); return }
        presentEvent(scripts[0], flags: flags, preserveStage: preserveStage) { [weak self] _ in
            guard let self = self else { return }
            if scripts.count <= 1 {
                then()
            } else {
                self.presentEvents(Array(scripts.dropFirst()), flags: flags, preserveStage: preserveStage, then: then)
            }
        }
    }

    /// Central `onEventFinished(eventId)` hook (G05 endings/credits, G06 may extend). `Flow`'s own
    /// navigation is performed by the per-call `onFinish`; debug-only event runs return to title.
    func dgEventFinished(_ eventId: String) {
        dgLog("StageVC: onEventFinished \(eventId) endings=\(eventScene?.endingAchieved ?? []) retryFrom=\(eventScene?.retryFrom ?? 0)\n")
    }

    private func afterEventScript(_ eventId: String) {
        if debugScreen == "event" || debugScreen == "ending" {
            dgLog("StageVC: debug event \(eventId) finished, returning to title\n")
            showTitle()
        }
    }
}

extension DialogueRunner {
    func autoAdvanceOff() {
        autoAdvance = false
    }
}

// MARK: - Platform lifecycle (G14 PlatformLifecycle)

extension StageVC: DGPlatformSuspendable {
    /// App inactive / background / audio interruption: drop remote touch captures and freeze the
    /// current dialogue auto-advance (snapshot whether it was already paused by a dialog).
    func dgPlatformSuspend() {
        dgDropRemoteTouches(reason: "suspend")
        DGTouchPointer.shared.clear()
        if let r = runner, !r.paused, !r.finished, !r.cancelled {
            dgRunnerWasRunning = true
            r.pause()
        }
    }
    func dgPlatformResume() {
        if dgRunnerWasRunning {
            dgRunnerWasRunning = false
            runner?.resume()
        }
        let deferred = dgDeferred
        dgDeferred.removeAll()
        if !deferred.isEmpty { dgLog("Flow: resume flushed deferred actions=\(deferred.count)\n") }
        for fn in deferred { fn() }
    }
}

// MARK: - MenuGlyphView (top-left HUD hamburger + card icon)

final class MenuGlyphView: UIView {
    var onMenu: (() -> Void)?
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ rect: CGRect) {
        let c = UIColor(white: 0.92, alpha: 0.95)
        c.setFill()
        // hamburger
        let r = CGRect(x: 4, y: 10, width: 56, height: 10)
        UIBezierPath(roundedRect: r, cornerRadius: 2).fill()
        UIBezierPath(roundedRect: r.offsetBy(dx: 0, dy: 16), cornerRadius: 2).fill()
        UIBezierPath(roundedRect: r.offsetBy(dx: 0, dy: 32), cornerRadius: 2).fill()
        // small card icon
        let cr = CGRect(x: 72, y: 12, width: 34, height: 44)
        let p = UIBezierPath(roundedRect: cr, cornerRadius: 4)
        c.setStroke(); p.lineWidth = 4; p.stroke()
        let inner = UIBezierPath()
        inner.move(to: CGPoint(x: cr.minX + 6, y: cr.midY - 4))
        inner.addLine(to: CGPoint(x: cr.maxX - 6, y: cr.midY - 4))
        inner.move(to: CGPoint(x: cr.minX + 6, y: cr.midY + 6))
        inner.addLine(to: CGPoint(x: cr.maxX - 6, y: cr.midY + 6))
        inner.lineWidth = 3; inner.stroke()
        // little notch
        c.setFill()
        UIBezierPath(roundedRect: CGRect(x: 78, y: 6, width: 22, height: 8), cornerRadius: 2).fill()
    }
}
