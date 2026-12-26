import UIKit

// MARK: - G11 Front end: Language select / Boot / Title / Difficulty / TitleLine / Exit
//
// Ports of the original front-end screens (reference source, DGMenus.cpp / DGScript.cpp / DGUI.cpp):
//   UDGLanguageSelect  -> WB_LanguageSelect   (showLanguageSelect)
//   UDGBoot            -> WB_Boot             (showBoot, bootLogo, bootFinish)
//   UDGTitle           -> WB_Title            (showTitle, title*Pressed, startTitleGame, playTitleResult)
//   UDGConfirm         -> WB_Setting_Confirm  (presentConfirm)
//   UDGTutorial        -> WB_TutorialDialog   (TutorialDialogController, presentTutorial)
//   UDGDifficulty +
//   UDGGauge / UDGCoin -> WB_DifficultySelect (openDifficulty, DifficultyController)
//   UDGDialogue Say    -> WB_MainGame_DialogueText (TitleDialogue; TitleLine CS_Title_*)
//
// The audio subsystem belongs to G01: every SE / BGM request goes through FrontEndAudio, which forwards
// the cue to the shared AudioEngine (same calls the baseline title/difficulty code used).
// There is no original "gallery / replay / CG list" screen in the reference build (searched Gallery /
// ComicList / CGList / Replay / SpecialArt in the decompiled player); the comics and CG viewer is
// WB_ComicEvent in Flow.swift, the credits roll (WB_Credits) is G05.

enum FrontEndAudio {
    static func se(_ name: String) {
        dgLog("FE: SE \(name)\n")
        AudioEngine.shared.playSE(name, ui: true)
    }
    static func bgm(_ name: String, fadeIn: Double = 0, fadeOut: Double = 0) {
        dgLog("FE: BGM \(name) fadeIn=\(fadeIn) fadeOut=\(fadeOut)\n")
        let f = fadeIn > 0 ? fadeIn : (fadeOut > 0 ? fadeOut : 1)
        AudioEngine.shared.playBGM(name, fade: Float(f))
    }
    static func stopBGM(_ fade: Double = 0) {
        dgLog("FE: StopBGM fade=\(fade)\n")
        AudioEngine.shared.stopBGM(fade: Float(fade > 0 ? fade : 3))
    }
    static func setBGMVolume(_ v: Double, _ fade: Double) {
        dgLog("FE: SetBGMVolume \(v) fade=\(fade)\n")
        AudioEngine.shared.musicLevel(Float(v), duration: Float(fade))
    }
}

// MARK: - UDGDialogue on WB_MainGame_DialogueText (Say / Put / Complete / Hide / Tick1)

/// One CS_Title_* `Dialogue` statement shown in a WB_MainGame_DialogueText component instance
/// (`scope` inside `tree`), ported from DGMenus.cpp:40-82 (UDGDialogue) and DGScript.cpp Say /
/// TitleLine / TitleRemark.
///  - Say: split on the first "\n" (max 2 lines, further newlines in line 2 become spaces);
///    WidgetSwitcher_0 = 1 when two lines; the *_Size text blocks hold the whole line so the
///    widget is measured before typing; Image_WaitNext opacity 0 + WaitLoop stopped; root
///    visible (3) and opacity 1; FadeIn .2 s when it was hidden. Typewriter per
///    Settings->TextSpeed: {.2, .1, .1/3, 0} s per letter (1 letter / 1 letter / 3 letters / instant).
///  - Tick1: while typing Shown advances; when Shown reaches Len T = 0 (and WaitLoop starts for
///    Stay < 0); afterwards T runs and Stay >= 0 fades out over .2 s past Stay. An auto line
///    (Stay = 1e9, UDGDirector::Say) stays visible until the next line / `Dialogue ""` / stage change.
///  - Put / Complete / Hide / Read / Typing follow UDGDialogue exactly.
///  - Script driver: `Dialogue Auto` completes when Read() (Shown >= Len && T >= 1) or on a tap
///    (Typing -> Complete; else cut, line stays visible); then the optional trailing script `Wait`
///    runs and, for `hideAtEnd`, `Dialogue ""` hides the line. `onScriptEnd` is the script end;
///    TitleLine's Done is scheduled .01 s later (TitleRemark never ends).
final class TitleDialogue {
    enum Stage { case reading, trailing, finished }

    weak var tree: WBTreeView?
    let scope: WBNodeView
    let text: String
    let auto: Bool
    let trailingWait: Double
    let hideAtEnd: Bool
    private var onScriptEnd: (() -> Void)?

    // UDGDialogue state
    private var l0 = ""
    private var l1 = ""
    private var two = false
    private var len = 0
    private var shown = 0
    private var t = 0.0
    private var on = false
    private var stay = 1e9
    private var fadeT = -1.0
    private var fadeLen = 0.2
    // script driver state
    private var waitT = 0.0
    private var phase: Stage = .reading
    private var cancelled = false
    private(set) var scriptDone = false

    init(tree: WBTreeView, scope: WBNodeView, text: String, auto: Bool, trailingWait: Double, hideAtEnd: Bool, onScriptEnd: (() -> Void)?) {
        self.tree = tree
        self.scope = scope
        self.text = text
        self.auto = auto
        self.trailingWait = trailingWait
        self.hideAtEnd = hideAtEnd
        self.onScriptEnd = onScriptEnd
    }

    /// UDGDialogue::Ready: TextBlock_1Line empty + Hidden(2) — hidden, not collapsed: the settings
    /// page counts on its height.
    static func ready(on tree: WBTreeView, scope: WBNodeView) {
        tree.setText(scope, "TextBlock_1Line", "")
        tree.setVis(scope, 2)
    }

    /// UDGDirector::Say: empty text hides the line and returns at once (`Dialogue ""`).
    func start() {
        guard let tree = tree else { scriptEnd(); return }
        let s = text.replacingOccurrences(of: "\r", with: "")
        if s.isEmpty {
            hide()
            scriptEnd()
            return
        }
        let parts = s.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
        two = parts.count >= 2
        l0 = two ? String(parts[0]) : s
        l1 = two ? String(parts[1]).replacingOccurrences(of: "\n", with: " ") : ""
        len = l0.count + l1.count
        shown = 0
        t = 0
        stay = auto ? 1e9 : -1
        phase = .reading
        let wasOn = on
        tree.setSwitcher(scope, "WidgetSwitcher_0", two ? 1 : 0)
        if two {
            tree.setText(scope, "TextBlock_2Line_Size_0", l0)
            tree.setText(scope, "TextBlock_2Line_Size_1", l1)
        } else {
            tree.setText(scope, "TextBlock_1Line_Size", l0)
        }
        if let w = tree.find(scope, "Image_WaitNext") { tree.setOpacity(w, 0) }
        tree.stop("WaitLoop", scope: scope)
        tree.setVis(scope, 3)
        tree.setOpacity(scope, 1)
        on = true
        put()
        if !wasOn {
            // FadeIn (.2 s) — the original track targets the component root binding
            // (WB_MainGame_Dialogue_C_48), which WBView's anim pose does not map; fade manually.
            fadeLen = max(0.001, Double(num(tree.animDef("FadeIn", scope: scope)?["len"], 0.2)))
            fadeT = 0
            tree.setOpacity(scope, 0)
        }
    }

    /// UDGDialogue::Put: two-line prefixes L0 / L1; single line L0.
    private func put() {
        guard let tree = tree else { return }
        let n = max(0, min(shown, len))
        if two {
            let a = String(l0.prefix(min(n, l0.count)))
            let b = n > l0.count ? String(l1.prefix(min(n - l0.count, l1.count))) : ""
            tree.setText(scope, "TextBlock_2Line_0", a)
            tree.setText(scope, "TextBlock_2Line_1", b)
        } else {
            tree.setText(scope, "TextBlock_1Line", String(l0.prefix(n)))
        }
    }

    /// UDGDialogue::Complete: Shown = Len; T = 0; Put().
    func complete() {
        shown = len
        t = 0
        put()
    }

    /// UDGDialogue::Hide: bOn = false; Hidden(2).
    func hide() {
        on = false
        tree?.setVis(scope, 2)
    }

    var typing: Bool { shown < len }
    /// UDGDialogue::Read.
    var read: Bool { shown >= len && t >= 1 }

    /// UDGDialogue::Tick1 + the director's Say wait (Auto: Read() or tap; Manual: tap after typing).
    func tick(_ dt: CGFloat) {
        guard !cancelled, let tree = tree else { return }
        let d = Double(dt)
        if fadeT >= 0 {
            fadeT += d
            if fadeT >= fadeLen {
                fadeT = -1
                tree.setOpacity(scope, 1)
            } else {
                tree.setOpacity(scope, CGFloat(fadeT / fadeLen))
            }
        }
        if on {
            t += d
            if shown < len {
                // DGMenus.cpp:66 PerLetter = { .2f, .1f, .1f / 3, 0.f }.
                let spd = min(3, max(0, Settings.shared.value(.textSpeed)))
                let D = Settings.textSpeedPerLetter[spd]
                let N = D > 0 ? min(len, Int(floor(t / D))) : len
                if N != shown {
                    shown = N
                    put()
                }
                if shown >= len {
                    t = 0
                    if stay < 0 {
                        // Stay < 0: WaitLoop forever, started at .7 s (From(WaitLoop, .7f)).
                        tree.play("WaitLoop", scope: scope, loops: 0)
                        if let p = tree.plays.last(where: { $0.anim == "WaitLoop" && $0.scope === scope }) { p.t = 0.7 }
                    }
                }
            } else if stay >= 0 {
                if t > stay {
                    tree.setOpacity(scope, CGFloat(max(0, min(1, 1 - (t - stay) / 0.2))))
                }
                if t > stay + 0.2 {
                    hide()
                }
            }
        }
        guard !scriptDone else { return }
        switch phase {
        case .reading:
            if auto, read { afterSay() }
        case .trailing:
            waitT += d
            if waitT >= trailingWait { finishScript() }
        case .finished:
            break
        }
    }

    /// UDGDirector::Say auto branch after the wait: optional script `Wait`, then the script ends.
    private func afterSay() {
        if trailingWait > 0 {
            phase = .trailing
            waitT = 0
        } else {
            finishScript()
        }
    }

    private func finishScript() {
        guard !scriptDone, !cancelled else { return }
        // `Dialogue ""` at the end of CS_Title_Settings hides the remark line.
        if hideAtEnd { hide() }
        phase = .finished
        scriptEnd()
    }

    private func scriptEnd() {
        guard !scriptDone else { return }
        scriptDone = true
        phase = .finished
        let cb = onScriptEnd
        onScriptEnd = nil
        cb?()
    }

    /// UDGTitle::Key / UDGDirector::Key: bNext while the line is up. Typing -> Complete (T = 0);
    /// not typing -> cut (bCut): the script goes on and the line stays visible.
    func tap() {
        guard !cancelled, !scriptDone, phase == .reading else { return }
        if shown < len {
            complete()
        } else {
            if !auto { FrontEndAudio.se("TextNext") }
            afterSay()
        }
    }

    /// Screen left / settings closed: stop WaitLoop and return the component to Ready state.
    func cancel() {
        cancelled = true
        scriptDone = true
        phase = .finished
        on = false
        onScriptEnd = nil
        fadeT = -1
        if let tree = tree {
            tree.stop("WaitLoop", scope: scope)
            if let w = tree.find(scope, "Image_WaitNext") { tree.setOpacity(w, 0) }
            tree.setOpacity(scope, 1)
            Self.ready(on: tree, scope: scope)
        }
    }
}

// MARK: - UDGTutorial (WB_TutorialDialog)

final class TutorialDialogController {
    weak var tree: WBTreeView?
    let scope: WBNodeView
    var age: CGFloat = 0
    var out: CGFloat = -1
    var done = false
    var onBack: (() -> Void)?

    init(tree: WBTreeView, scope: WBNodeView, onBack: @escaping () -> Void) {
        self.tree = tree
        self.scope = scope
        self.onBack = onBack
    }

    /// UDGTutorial::Tick1: fade in over .2 s (opacity Age/.2); after OnBack fade out over .2 s then close + Done.
    func tick(_ dt: CGFloat) {
        guard !done, let tree = tree else { return }
        if age < 0.2 {
            age += dt
            tree.setOpacity(scope, min(age / 0.2, 1))
        }
        if out >= 0 {
            out += dt
            tree.setOpacity(scope, max(0, 1 - out / 0.2))
            if out >= 0.2 { close() }
        }
    }

    /// UDGTutorial::OnBack: ignored while Age < .2 or already fading out.
    func pressOk() {
        guard !done, out < 0, age >= 0.2 else { return }
        out = 0
    }

    func close() {
        guard !done else { return }
        done = true
        if let tree = tree {
            if tree.modalScope === scope { tree.modalScope = nil }
            tree.removeScope(scope)
        }
        let cb = onBack
        onBack = nil
        cb?()
    }
}

// MARK: - UDGDifficulty / UDGGauge / UDGCoin (modal over WB_Title)

final class DifficultyController {
    weak var vc: StageVC?
    let tree: WBTreeView
    var sel = 0
    var closed = false
    var helpReturnFocus: WBNodeView?
    private var helpCtl: TutorialDialogController?

    init(vc: StageVC, tree: WBTreeView, sel: Int) {
        self.vc = vc
        self.tree = tree
        self.sel = min(1, max(0, sel))
    }

    private func findDeep(_ v: WBNodeView, _ name: String) -> WBNodeView? {
        if v.node.name == name { return v }
        for c in v.children { if let r = findDeep(c, name) { return r } }
        return nil
    }

    /// UDGDifficulty::Ready: SE Opendialog; Sel = Progress->Difficulty; Choose(Sel); FirstFocus = card[Sel].
    /// UDGCoin::Ready (the WB_Coin inside WB_DifficultySelect): Pose("In", 10); Show("Overlay_0", false);
    /// Set(Progress->Coins) (bAnim false -> Value = N, Money_text = N).
    func ready() {
        FrontEndAudio.se("Opendialog")
        if let coin = tree.find("WB_Coin") {
            tree.pose("In", 10, scope: coin)
            tree.setVis(coin, "Overlay_0", 1)
            tree.setText(coin, "Money_text", "\(dgProgress.coins)")
        }
        choose(sel)
        let b = tree.button(named: sel == 0 ? "Card_Normal" : "Card_Hard")
        tree.focus(b, quiet: true)
    }

    func cardPressed(_ d: Int) {
        guard !closed else { return }
        choose(d)
    }

    /// UDGDifficulty::Choose(D): Sel = D; Image_Check visibility (I == D ? HitTestInvisible : Hidden);
    /// Gauge.Init(TotalXP, LevelAt(TotalXP, D), D); stat texts from LevelRow(L).
    func choose(_ d: Int) {
        sel = min(1, max(0, d))
        for i in 0...1 {
            let cardName = i == 0 ? "Card_Normal" : "Card_Hard"
            guard let card = tree.find(cardName), let ic = findDeep(card, "Image_Check") else { continue }
            tree.setVis(ic, i == sel ? 3 : 2)
        }
        refreshGaugeAndStats()
    }

    /// UDGGauge::Init(XP, L, Diff) + Stat(AlcoholMax / LP / TrickCount / HandLimit, L).
    private func refreshGaugeAndStats() {
        let D = sel
        let mx = max(1, GameData.shared.levels.count)
        let l = level_at(dgProgress.totalXP, D)
        let n = min(max(0, l), mx - 1)
        let base = xp_for(n, D)
        let next = max(0, xp_for(n + 1, D) - base)
        let have = min(max(dgProgress.totalXP - base, 0), next)
        tree.setText("Text_CurrentXP", "\(have)")
        tree.setText("Text_NextXP", "\(next)")
        tree.setText("Text_CurrentLevel", "\(l)")
        tree.setText("Text_MaxLevel", "\(mx)")
        let pct = next > 0 ? Double(have) / Double(next) : 1.0
        tree.setProp("ProgressBar", "Percent", pct)
        let lv = GameData.shared.level(max(1, l))
        tree.setText("Text_AlcoholMax", "\(lv.alcoholMax)")
        tree.setText("Text_LP", "\(lv.lp)")
        tree.setText("Text_InitialHandCount", "\(lv.trickCount)")
        tree.setText("Text_HandLimit", "\(lv.handLimit)")
        dgLog("FE: Difficulty Choose \(sel) XP=\(dgProgress.totalXP) L=\(l) gauge=\(have)/\(next) stats alcohol=\(lv.alcoholMax) lp=\(lv.lp) hand=\(lv.trickCount)/\(lv.handLimit)\n")
    }

    /// YesButton: UDGDifficulty closes the dialog then runs Picked(Sel) -> UDGTitle NewGame(Sel) + StartGame(true).
    func yesPressed() {
        guard !closed, let vc = vc else { return }
        let d = sel
        close(restoreFocus: false)
        vc.difficultyChosen = d
        vc.pendingNewDifficulty = d
        vc.runPrepared = false
        native_new_game(d)
        vc.runPrepared = true
        vc.level = max(1, G.level)
        dgLog("FE: NewGame diff=\(d) level=\(G.level) p_level=\(G.p_level) lives=\(G.lives) coins=\(G.coins) xp=\(G.xp)\n")
        vc.startTitleGame(bNew: true, challenge: false)
    }

    /// NoButton: SE CancelSelected, Close (returns to the title).
    func noPressed() {
        guard !closed else { return }
        FrontEndAudio.se("CancelSelected")
        close(restoreFocus: true)
    }

    /// HelpButton (inside WB_Coin or WB_GameOver_Gauge): UDGUI::Tutorial(title, body).
    func helpPressed(_ helpPrefix: String) {
        guard !closed, tree.modalScope == nil else { return }
        helpReturnFocus = tree.focusedButton
        FrontEndAudio.se("OpenInfoPanel")
        guard let scope = tree.addComponent("WB_TutorialDialog") else { return }
        tree.setLoc(scope, "Text_Title", table: "Help", key: helpPrefix + "_TITLE")
        tree.setLoc(scope, "Text_Body", table: "Help", key: helpPrefix + "_TEXT")
        tree.setOpacity(scope, 0)
        let ctl = TutorialDialogController(tree: tree, scope: scope) { [weak self] in
            guard let self = self, !self.closed else { return }
            self.helpCtl = nil
            self.tree.focus(self.helpReturnFocus, quiet: true)
            self.helpReturnFocus = nil
        }
        helpCtl = ctl
        if let ok = tree.button(in: scope, named: "OkButton") {
            ok.onPress = { [weak ctl] in ctl?.pressOk() }
        }
        tree.modalScope = scope
        tree.focus(tree.button(in: scope, named: "OkButton"), quiet: true)
        tree.tickHandlers.append { [ctl] dt in ctl.tick(dt) }
        dgLog("FE: Tutorial \(helpPrefix) opened\n")
    }

    /// Back / Escape while top of stack: UDGTutorial::OnBack (fade out) when a tutorial is open
    /// (DGMenus.cpp:224), else UDGDifficulty::OnBack (CancelSelected + Close, DGMenus.cpp:476).
    func backPressed() {
        guard !closed else { return }
        if let h = helpCtl { h.pressOk(); return }
        noPressed()
    }

    func close(restoreFocus: Bool) {
        guard !closed else { return }
        closed = true
        helpCtl = nil
        if tree.modalScope != nil { tree.modalScope = nil }
        tree.removeFromSuperview()
        if let vc = vc {
            if vc.diffVC === self { vc.diffVC = nil }
            if let t = vc.titleTree {
                t.tickPaused = false
                if restoreFocus {
                    let b = progress_has_save() ? t.button(named: "Button_Continue") : t.button(named: "Button_NewGame")
                    t.focus(b, quiet: true)
                }
            }
        }
    }
}

// MARK: - StageVC front-end screens

extension StageVC {

    /// UDGDirector::TitleLine / TitleRemark: run one CS_Title_* `Dialogue` on a
    /// WB_MainGame_DialogueText component scope. TitleLine calls `done` .01 s after the script
    /// ends (and then waits forever); TitleRemark passes `done: nil` (the settings remark is
    /// ended by the script's own `Wait .5` + `Dialogue ""` and the screen close).
    @discardableResult
    func runTitleDialogue(_ text: String, on tree: WBTreeView, scope: WBNodeView?, auto: Bool = true,
                          trailingWait: Double = 0, hideAtEnd: Bool = false,
                          done: (() -> Void)? = nil) -> TitleDialogue? {
        guard let dlgScope = scope else {
            dgLog("FE: TitleLine skipped (no WB_MainGame_DialogueText scope)\n")
            if let d = done { after(0.01) { d() } }
            return nil
        }
        titleDialogue?.cancel()
        let ctl = TitleDialogue(tree: tree, scope: dlgScope, text: text, auto: auto,
                                trailingWait: trailingWait, hideAtEnd: hideAtEnd) { [weak self] in
            guard let cb = done else { return }
            // TitleLine: `co_await Run(S); UI()->After(.01f, Done); for (;;) Wait(10)`.
            self?.after(0.01) { cb() }
        }
        titleDialogue = ctl
        tree.tickHandlers.append { [weak ctl] dt in ctl?.tick(dt) }
        ctl.start()
        return ctl
    }

    // MARK: UDGConfirm (WB_Setting_Confirm)

    /// UDGConfirm::Ready: SE Opendialog; Play FadeIn; Yes/No give the answer after closing.
    @discardableResult
    func presentConfirm(message: String, onYes: @escaping () -> Void, onNo: @escaping () -> Void) -> WBTreeView? {
        guard let node = WBStore.shared.component("WB_Setting_Confirm") else {
            dgLog("FE: WB_Setting_Confirm component missing\n")
            onNo()
            return nil
        }
        let dlg = WBTreeView(component: node)
        dlg.frame = stage.bounds
        dlg.setText("MessageText", message)
        stage.addSubview(dlg)
        FrontEndAudio.se("Opendialog")
        if dlg.animDef("FadeIn", scope: nil) != nil { dlg.play("FadeIn") }
        var answered = false
        dlg.onClick("YesButton") { [weak dlg] in
            guard !answered else { return }
            answered = true
            dlg?.removeFromSuperview()
            onYes()
        }
        dlg.onClick("NoButton") { [weak dlg] in
            guard !answered else { return }
            answered = true
            dlg?.removeFromSuperview()
            onNo()
        }
        dlg.onBackSwipe = { [weak dlg] in
            guard !answered else { return }
            answered = true
            dlg?.removeFromSuperview()
            onNo()
        }
        return dlg
    }

    // MARK: UDGLanguageSelect (WB_LanguageSelect)

    func showLanguageSelect() {
        clearStage()
        runPrepared = false
        stage.backgroundColor = .black
        guard let def = WBStore.shared.screen("WB_LanguageSelect") else { showBoot(); return }
        let tree = WBTreeView(screen: def)
        tree.frame = stage.bounds
        langTree = tree
        // Fam standby: original Movie("Fam", FemmeBoot, true, true) plays Fam/T_FAM_STANDBY_A_TYPEC_07
        // on the Fam image (MI_Boot_Fam_ChromaKey). Relayout first so the image's frame is known.
        tree.relayout()
        if let famNode = tree.find("Fam") {
            let lf = famNode.layoutFrame
            let r = (lf.width > 2 && lf.height > 2) ? lf : stage.bounds
            if let mv = MovieView(movie: "Fam/T_FAM_STANDBY_A_TYPEC_07", loop: true) {
                mv.frame = r
                mv.setAspectFill(false)
                mv.backgroundColor = .clear
                mv.isUserInteractionEnabled = false
                stage.addSubview(mv)
                mv.play()
                langFam = mv
            } else {
                dgLog("FE: PENDING ASSET Fam/T_FAM_STANDBY_A_TYPEC_07 movie missing (LanguageSelect)\n")
            }
            tree.setVis(nil, "Fam", 1)
        }
        tree.setVis(nil, "black", 1)   // stage black stays behind; lets the Fam movie layer show through
        stage.addSubview(tree)
        // FillLanguages: WB_Setting_ChoiceButtonLang, ComponentText UI/SYS_05BTN_LNG_<key>, 4 columns.
        if let panel = tree.find("LanguageButtonBox") {
            for (i, lang) in Settings.languages.enumerated() {
                guard let node = WBStore.shared.component(
                    "WB_Setting_ChoiceButtonLang",
                    overrides: ["ComponentText": ["table": "UI", "key": "SYS_05BTN_LNG_" + lang.key]]
                ) else { continue }
                node.name = "Lang_\(i)"
                let v = panel.addDynamicChild(node)
                if let btn = tree.button(in: v, named: "NavButton") {
                    btn.onPress = { [weak self] in self?.languagePicked(i) }
                }
            }
            tree.relayout()
        }
        // Chosen = index of FDGData::Language(); default English when unset.
        let cur = Settings.shared.effectiveLanguage.lowercased()
        langChosen = Settings.languages.firstIndex(where: { $0.code.lowercased() == cur }) ?? 0
        markLanguage(langChosen)
        tree.onClick("DecideButton") { [weak self] in self?.languageDecide() }
        if let b = tree.button(named: "Lang_\(langChosen)") { tree.focus(b, quiet: true) }
        dgLog("FE: LanguageSelect open chosen=\(langChosen) lang=\(Settings.shared.effectiveLanguage)\n")
    }

    /// UDGLanguageSelect::Mark: SelectedImage HitTestInvisible(3) + opacity 1 when selected, Collapsed(1) + 0 otherwise.
    func markLanguage(_ chosen: Int) {
        guard let tree = langTree else { return }
        for i in 0..<Settings.languages.count {
            guard let row = tree.find("Lang_\(i)"), let sel = tree.find(row, "SelectedImage") else { continue }
            let on = i == chosen
            sel.visOverride = on ? 3 : 1
            sel.animVis = nil
            sel.animOpacity = nil
            sel.isHidden = !on
            sel.node.props["RenderOpacity"] = on ? 1.0 : 0.0
            sel.applyVisual()
            sel.setNeedsDisplay()
        }
        tree.relayout()
    }

    /// Language button press: Chosen = I; FDGData::SetLanguage(key); Mark(); RefreshTexts().
    func languagePicked(_ i: Int) {
        guard let tree = langTree, i >= 0, i < Settings.languages.count else { return }
        langChosen = i
        let code = Settings.languages[i].code
        Settings.shared.setLanguage(code)
        refreshAllTexts()
        markLanguage(i)
        tree.focus(tree.button(named: "Lang_\(i)"), quiet: true)
        dgLog("FE: LanguageSelect pick \(code) (\(uiT("SYS_05BTN_LNG_" + Settings.languages[i].key)))\n")
    }

    /// DecideButton: Settings->Language = key; SaveSettings; GoBoot.
    func languageDecide() {
        guard langChosen >= 0, langChosen < Settings.languages.count else { return }
        let code = Settings.languages[langChosen].code
        Settings.shared.setLanguage(code)
        Settings.shared.save()
        // DecideButton's own press sound (ClickButton) is played by WBTreeView before onPress.
        dgLog("FE: LanguageSelect Decide -> \(code) -> Boot\n")
        showBoot()
    }

    // MARK: UDGBoot (WB_Boot)

    func showBoot() {
        clearStage()
        runPrepared = false
        stage.backgroundColor = .black
        bootPhase = 0
        guard let def = WBStore.shared.screen("WB_Boot") else { showTitle(); return }
        let tree = WBTreeView(screen: def)
        tree.frame = stage.bounds
        bootTree = tree
        // Fam standby movie replaces MI_Boot_Fam_ChromaKey (texture absent from the manifest).
        // Relayout first so the Fam image's frame is known (Show/Hidden nodes laid out zero).
        tree.relayout()
        var famWrapper: UIView? = nil
        if let famNode = tree.find("Fam") {
            let lf = famNode.layoutFrame
            let r = (lf.width > 2 && lf.height > 2) ? lf : stage.bounds
            let wrap = UIView(frame: r)
            wrap.backgroundColor = .clear
            wrap.clipsToBounds = true
            wrap.isUserInteractionEnabled = false
            wrap.alpha = 0
            if let mv = MovieView(movie: "Fam/T_FAM_STANDBY_A_TYPEC_07", loop: true) {
                mv.frame = wrap.bounds
                mv.setAspectFill(false)
                mv.backgroundColor = .clear
                mv.isUserInteractionEnabled = false
                wrap.addSubview(mv)
                mv.play()
                bootFam = mv
            } else {
                dgLog("FE: PENDING ASSET Fam/T_FAM_STANDBY_A_TYPEC_07 movie missing (Boot)\n")
            }
            stage.addSubview(wrap)
            famWrapper = wrap
            tree.setVis(nil, "Fam", 1)
            tree.setVis(nil, "black", 1)
        }
        stage.addSubview(tree)
        tree.setVis(nil, "SkipButton", 1)
        tree.setVis(nil, "AA_logo", 1)
        tree.onBackgroundTap = { [weak self] in self?.bootKey() }
        tree.onClick("SkipButton") { [weak self] in self?.bootFinish() }
        // Start (5.5 s) fades Attention + Fam; sync the movie layer with the Fam node opacity.
        tree.tickHandlers.append { [weak self, weak tree, weak famWrapper] _ in
            guard let self = self, let tree = tree, self.bootPhase == 0 else { return }
            if let fam = tree.find("Fam"), let w = famWrapper { w.alpha = fam.alpha }
        }
        tree.play("Start", done: { [weak self] in self?.bootLogo() })
        dgLog("FE: Boot open lang=\(Settings.shared.effectiveLanguage)\n")
    }

    /// UDGBoot::OnKey (Age >= .15): Phase 0 stops Start and goes to Logo; Phase 1 finishes.
    func bootKey() {
        guard let tree = bootTree else { return }
        if tree.age < 0.15 { return }
        if bootPhase == 0 {
            tree.stop("Start")
            bootLogo()
        } else if bootPhase == 1 {
            bootFinish()
        }
    }

    /// UDGBoot::Logo: Phase 1; StopMovies; hide Fam/Attention; show AA_logo + SkipButton;
    /// Movie AA_logo = Logo/T_PRERENDER_OP_{JP,SC,EN} non-looping -> Finish.
    func bootLogo() {
        guard bootPhase == 0, let tree = bootTree else { return }
        bootPhase = 1
        tree.stop("Start")
        bootFam?.superview?.removeFromSuperview()
        bootFam?.pause()
        bootFam = nil
        tree.setVis(nil, "Fam", 1)
        tree.setVis(nil, "Attention", 1)
        tree.setVis(nil, "AA_logo", 3)
        tree.setVis(nil, "SkipButton", 3)
        if let skip = tree.find("SkipButton") {
            tree.setLoc(skip, "LabelText", table: "UI", key: "SYS_05BTN_EVT_000")
        }
        let lang = Settings.shared.effectiveLanguage
        let suffix = lang == "ja" ? "JP" : (lang == "zh-hans" ? "SC" : "EN")
        let rel = "Logo/T_PRERENDER_OP_" + suffix
        if let mv = MovieView(movie: rel, loop: false) {
            mv.frame = stage.bounds
            mv.setAspectFill(true)
            mv.backgroundColor = .black
            mv.isUserInteractionEnabled = false
            stage.insertSubview(mv, belowSubview: tree)
            mv.play()
            bootMovie = mv
            mv.onEnded = { [weak self] in self?.bootFinish() }
            dgLog("FE: Boot Logo movie \(rel) playing\n")
        } else {
            dgLog("FE: PENDING ASSET \(rel) (WB_Boot AA_logo movie absent from manifest) -> Finish\n")
            bootFinish()
        }
    }

    /// UDGBoot::Finish: Phase 2; StopMovies; After(.01) GoTitle.
    func bootFinish() {
        guard bootPhase != 2, bootTree != nil else { return }
        bootPhase = 2
        bootTree?.stop("Start")
        bootTree?.stopMovies()
        bootFam?.superview?.removeFromSuperview()
        bootFam?.pause()
        bootFam = nil
        bootMovie?.pause()
        bootMovie = nil
        dgLog("FE: Boot Finish -> Title\n")
        after(0.01) { [weak self] in self?.showTitle() }
    }

    // MARK: UDGTitle (WB_Title)

    func titleLogoIndex() -> Int {
        let l = Settings.shared.effectiveLanguage.lowercased()
        if l == "ja" { return 1 }
        if l == "zh-hans" { return 2 }
        return 0
    }

    /// Ready + LanguageChanged texts: Version / copyright / WB_Title_Logo switcher.
    func applyTitleLocalized() {
        guard let tree = titleTree else { return }
        tree.setText("Version", sysT("SYS_VERSION_000"))
        tree.setText("©Alliance Arts Inc.", sysT("SYS_COPYRIGHT"))
        if let cv = tree.find("©Alliance Arts Inc.") {
            var f = asDict(cv.node.props["Font"]) ?? [:]
            f["Size"] = 24.0
            cv.node.props["Font"] = f
            if var sl = cv.node.slot, var ld = asDict(sl["LayoutData"]) {
                var off = asDict(ld["Offsets"]) ?? [:]
                off["Top"] = -178.0
                ld["Offsets"] = off; sl["LayoutData"] = ld; cv.node.slot = sl
            }
            cv.setNeedsDisplay()
        }
        if let logo = tree.find("WB_Title_Logo") {
            tree.setSwitcher(logo, "WidgetSwitcher_20", titleLogoIndex())
        }
    }

    func showTitle() {
        clearStage()
        runPrepared = false
        stage.backgroundColor = .black
        titleBG = addTitleBG()
        guard let def = WBStore.shared.screen("WB_Title") else { return }
        let tree = WBTreeView(screen: def)
        tree.frame = stage.bounds
        stage.addSubview(tree)
        titleTree = tree
        // UDGTitle::Ready: hide Overlay_Issue / Box_StreamGuide / Button_DeleteSaveGame.
        tree.setVis(nil, "Overlay_Issue", 1)
        tree.setVis(nil, "Box_StreamGuide", 1)
        tree.setVis(nil, "Button_DeleteSaveGame", 1)
        // Button_Challenge iff Progress->bChallengeUnlocked; ChallengeNewBadge iff unlocked && !Seen.
        let unlocked = dgProgress.challengeUnlocked
        let seen = dgProgress.challengeSeen
        tree.setVis(nil, "Overlay_Challenge", unlocked ? 3 : 1)
        tree.setVis(nil, "Button_Challenge", unlocked ? 3 : 1)
        tree.setVis(nil, "ChallengeNewBadge", (unlocked && !seen) ? 3 : 1)
        applyTitleLocalized()
        // Button_Continue enabled iff HasSave.
        let hasSave = progress_has_save()
        tree.setEnabled("Button_Continue", hasSave)
        if !hasSave, let nav = tree.button(named: "Button_Continue") {
            var st = asDict(nav.node.props["WidgetStyle"]) ?? [:]
            if var d = asDict(st["Disabled"]) {
                d["TintColor"] = ["SpecifiedColor": [0.35, 0.35, 0.37, 0.8]]
                st["Disabled"] = d
                nav.node.props["WidgetStyle"] = st
                nav.setNeedsDisplay()
            }
        }
        // Ready: UDGDialogue::Ready — dialogue line cleared + Hidden(2), not collapsed; a title
        // TitleLine later shows it. ChoiceDialogDim collapsed until WB_ChoiseSimple is asking.
        if let dlg = tree.find("WB_MainGame_DialogueText") {
            TitleDialogue.ready(on: tree, scope: dlg)
        } else {
            tree.setVis(nil, "WB_MainGame_DialogueText", 2)
        }
        tree.setVis(nil, "ChoiceDialogDim", 1)
        tree.onBackgroundTap = { [weak self] in self?.titleDialogue?.tap() }
        // FirstFocus = Continue when HasSave else NewGame.
        if hasSave, let cont = tree.button(named: "Button_Continue") { tree.focus(cont, quiet: true) }
        else if let ng = tree.button(named: "Button_NewGame") { tree.focus(ng, quiet: true) }
        tree.onClick("Button_NewGame") { [weak self] in self?.titleNewGamePressed() }
        tree.onClick("Button_Continue") { [weak self] in self?.titleContinuePressed() }
        tree.onClick("Button_Challenge") { [weak self] in self?.titleChallengePressed() }
        tree.onClick("Button_Setting") { [weak self] in self?.titleSettingsPressed() }
        tree.onClick("Button_Credits") { [weak self] in self?.titleCreditsPressed() }
        tree.onClick("Button_Discord") { [weak self] in self?.openExternal("https://alliance-arts.co.jp/redirect/whoyou_discord/") }
        tree.onClick("Button_Twitter") { [weak self] in self?.openExternal("https://x.com/pukeygoddess") }
        tree.onClick("Button_Exit") { [weak self] in self?.titleExitPressed() }
        tree.onClick("Button_Issue") { }
        tree.onClick("Button_StreamGuide") { }
        tree.play("FadeInV2")
        FrontEndAudio.bgm("bgm010")
    }

    func openExternal(_ s: String) {
        guard !titleLocked, !titleAsking, settings == nil, diffVC == nil else { return }
        guard let u = URL(string: s) else { return }
        dgLog("FE: Title LaunchURL \(s)\n")
        UIApplication.shared.open(u, options: [:], completionHandler: nil)
    }

    /// Button_NewGame: HasSave ? Confirm(UI, SYS_05BTN_TTL_080) -> Difficulty() : Difficulty().
    func titleNewGamePressed() {
        guard !titleLocked, !titleAsking, settings == nil, diffVC == nil else { return }
        if progress_has_save() {
            presentConfirm(message: uiT("SYS_05BTN_TTL_080"), onYes: { [weak self] in self?.openDifficulty() }, onNo: { })
        } else {
            openDifficulty()
        }
    }

    /// Button_Continue: bChallenge = false; StartGame(false).
    func titleContinuePressed() {
        guard !titleLocked, !titleAsking, settings == nil, diffVC == nil, progress_has_save() else { return }
        bChallenge = false
        startTitleGame(bNew: false, challenge: false)
    }

    /// Button_Challenge: bChallengeSeen = true + Save + hide badge; Wins = ChallengeWins();
    /// Wins < 0 -> bChallenge = true; StartGame(false); else WB_ChoiseSimple asking (continue / restart).
    func titleChallengePressed() {
        guard !titleLocked, !titleAsking, settings == nil, diffVC == nil, dgProgress.challengeUnlocked else { return }
        if !dgProgress.challengeSeen {
            dgProgress.challengeSeen = true
            progress_save()
            titleTree?.setVis(nil, "ChallengeNewBadge", 1)
        }
        var wins = -1
        if let d = dgProgress.runChallenge, let st = try? JSONDecoder().decode(GameState.self, from: d) {
            wins = st.level_wins
        }
        if wins < 0 {
            bChallenge = true
            startTitleGame(bNew: false, challenge: true)
            return
        }
        showChallengeChoice(wins: wins)
    }

    func showChallengeChoice(wins: Int) {
        guard let tree = titleTree, challengeChoice == nil else { return }
        titleAsking = true
        tree.setVis(nil, "ChoiceDialogDim", 3)
        guard let panel = tree.addComponent("WB_ChoiseSimple", fullStage: true) else {
            titleAsking = false
            tree.setVis(nil, "ChoiceDialogDim", 1)
            return
        }
        challengeChoice = panel
        guard let box = tree.find(panel, "ChoicePanel") else { return }
        let turn = TextDB.shared.format(uiT("SYS_05BTN_TURN_010"), ["\(wins + 1)"])
        let labels = [uiT("SYS_05BTN_TTL_010") + " " + turn, uiT("SYS_05BTN_TTL_000")]
        for (i, label) in labels.enumerated() {
            guard let node = WBStore.shared.component("WB_ChoiseSimpleButton", overrides: ["ComponentText": label]) else { continue }
            node.name = "ChoiceSimple_\(i)"
            node.slot = ["t": "VerticalBoxSlot", "Padding": ["Top": 8.0, "Bottom": 8.0]]
            let v = box.addDynamicChild(node)
            if let btn = tree.button(in: v, named: "NavButton") {
                // DGMenus.cpp:158 X->SoundClick = ClickButton_Important; X->SoundFocus = FocusButton
                btn.soundClick = "ClickButton_Important"
                btn.soundFocus = "FocusButton"
                btn.onPress = { [weak self] in self?.challengeChoicePressed(i) }
            }
        }
        tree.relayout()
        if let first = tree.find("ChoiceSimple_0") {
            tree.focus(tree.button(in: first, named: "NavButton"), quiet: true)
        }
        dgLog("FE: Challenge choice wins=\(wins) labels=\(labels)\n")
    }

    func closeChallengeChoice() {
        guard let tree = titleTree else { challengeChoice = nil; return }
        if let p = challengeChoice { tree.removeScope(p) }
        challengeChoice = nil
        titleAsking = false
        tree.setVis(nil, "ChoiceDialogDim", 1)
        tree.focus(tree.button(named: "Button_Challenge"), quiet: true)
    }

    /// Choice press (I): close C; if !I: SE DoorBell, bChallenge = true, StartGame(false);
    /// else Confirm(UI, SYS_05BTN_TTL_081): Yes -> RunChallenge.Reset(); bChallenge = true; StartGame(false).
    func challengeChoicePressed(_ i: Int) {
        guard titleAsking, titleTree != nil else { return }
        closeChallengeChoice()
        if i == 0 {
            FrontEndAudio.se("DoorBell")
            bChallenge = true
            startTitleGame(bNew: false, challenge: true)
        } else {
            presentConfirm(message: uiT("SYS_05BTN_TTL_081"), onYes: { [weak self] in
                guard let self = self else { return }
                dgProgress.runChallenge = nil
                progress_save()
                self.bChallenge = true
                self.startTitleGame(bNew: false, challenge: true)
            }, onNo: { [weak self] in
                guard let self = self, let tree = self.titleTree else { return }
                self.titleAsking = false
                tree.setVis(nil, "ChoiceDialogDim", 1)
                tree.focus(tree.button(named: "Button_Challenge"), quiet: true)
            })
        }
    }

    /// Button_Setting: Open("WB_Setting", 120) + TitleRemark("CS_Title_Settings").
    /// The button press sound (ClickButton) is played by WBTreeView before onPress.
    func titleSettingsPressed() {
        guard !titleLocked, !titleAsking, settings == nil, diffVC == nil else { return }
        openSettings()
        guard let c = settings else { return }
        c.onClose = { [weak self] in self?.titleSettingsClosed() }
        // CS_Title_Settings rows: pick 1/4 Dialogue SYS_SETTINGS_000/010/020/030 Auto; Wait .5; Dialogue "".
        // TitleRemark never finishes, so there is no Done; closing WB_Setting (onClose) cancels the remark.
        guard let scope = c.tree.find("WB_MainGame_DialogueText") else {
            dgLog("FE: TitleRemark CS_Title_Settings skipped (no WB_MainGame_DialogueText scope)\n")
            return
        }
        TitleDialogue.ready(on: c.tree, scope: scope)
        let pick = ["SYS_SETTINGS_000", "SYS_SETTINGS_010", "SYS_SETTINGS_020", "SYS_SETTINGS_030"].randomElement() ?? "SYS_SETTINGS_000"
        dgLog("FE: TitleRemark CS_Title_Settings pick=\(pick)\n")
        runTitleDialogue(sysT(pick), on: c.tree, scope: scope, auto: true, trailingWait: 0.5, hideAtEnd: true, done: nil)
    }

    func titleSettingsClosed() {
        titleDialogue?.cancel()
        titleDialogue = nil
        guard let tree = titleTree else { return }
        tree.refreshAllText()
        tree.relayout()
        applyTitleLocalized()
        dgLog("FE: Settings closed -> title language logo updated\n")
    }

    /// Button_Credits: Open("WB_Credits", 120) with default RollData (DA_StaffRoll) via G05 CreditsController.
    func titleCreditsPressed() {
        guard !titleLocked, !titleAsking, settings == nil, diffVC == nil else { return }
        guard CreditsController.shared.presentCredits(on: stage) else {
            toast(uiT("SYS_05BTN_TTL_061"))
            return
        }
        dgLog("FE: Button_Credits -> WB_Credits (DA_StaffRoll credits via CreditsController)\n")
    }

    /// Button_Exit: Confirm(UI, SYS_05BTN_TTL_090); Yes -> LockInput, FadeInV2 reverse x1.5, StopBGM(3),
    /// WB_Common_Frame FadeOut, TitleLine("CS_Title_Exit", QuitGame).
    func titleExitPressed() {
        guard !titleLocked, !titleAsking, settings == nil, diffVC == nil else { return }
        presentConfirm(message: uiT("SYS_05BTN_TTL_090"), onYes: { [weak self] in self?.startTitleExit() }, onNo: { })
    }

    func startTitleExit() {
        guard let tree = titleTree, !titleLocked else { return }
        titleLocked = true
        // DGMenus.cpp:182 Button_Exit Yes: LockInput(true); Play(FadeInV2, 1.5, reverse);
        // StopBGM(3); WB_Common_Frame FadeOut; Director->TitleLine("CS_Title_Exit", QuitGame).
        tree.play("FadeInV2", speed: 1.5, reverse: true)
        FrontEndAudio.stopBGM(3)
        if let frame = tree.find("WB_Common_Frame") {
            tree.stop("FadeIn", scope: frame)
            tree.play("FadeOut", scope: frame)
        }
        // TitleLine("CS_Title_Exit"): Shared = Overlay("WB_GameMenu_QuitDialogue", 60) — her goodbye
        // stays readable above the director's global FadeOut 3.0 black shade (Z5).
        var hostTree = tree
        if let qdef = WBStore.shared.screen("WB_GameMenu_QuitDialogue") {
            let qt = WBTreeView(screen: qdef)
            qt.frame = stage.bounds
            stage.addSubview(qt)
            hostTree = qt
        } else {
            dgLog("FE: WB_GameMenu_QuitDialogue screen missing -> CS_Title_Exit on WB_Title (fallback)\n")
        }
        // CS_Title_Exit rows: SetBGMVolume(0, .3); PlaySE me007; FadeOut 3.0 Wait:false.
        FrontEndAudio.setBGMVolume(0, 0.3)
        FrontEndAudio.se("me007")
        if hostTree === tree {
            // Fallback without the quit overlay: WB_Title's own Black fades in under its dialogue.
            tree.play("BlackIn")
        } else {
            let shade = UIView(frame: stage.bounds)
            shade.backgroundColor = .black
            shade.alpha = 0
            shade.isUserInteractionEnabled = false
            stage.insertSubview(shade, belowSubview: hostTree)
            UIView.animate(withDuration: 3.0, animations: { shade.alpha = 1 })
        }
        let scope = hostTree.find("WB_MainGame_DialogueText")
        if hostTree !== tree, let sc = scope { TitleDialogue.ready(on: hostTree, scope: sc) }
        let pick = ["SYS_EXIT_000", "SYS_EXIT_010", "SYS_EXIT_020"].randomElement() ?? "SYS_EXIT_000"
        dgLog("FE: TitleLine CS_Title_Exit pick=\(pick)\n")
        runTitleDialogue(sysT(pick), on: hostTree, scope: scope, auto: true, trailingWait: 1.25, hideAtEnd: false) { [weak self] in
            guard let self = self, self.titleLocked else { return }
            dgLog("FE: TitleLine CS_Title_Exit done -> QuitGame (iOS has no QuitGame API; exiting process)\n")
            self.after(0.15) { exit(0) }
        }
    }

    // MARK: UDGTitle::StartGame + UDGDirector::Main(Play)

    /// StartGame(bNew): LockInput; new -> SE DoorBell else StopBGM(3); FadeInV2 reverse x1.5;
    /// WB_Common_Frame FadeOut; door movie Event/T_PRERENDER_DOOR_OPEN; After(2) Play("BlackIn");
    /// TitleLine(CS_Title_NewGame | CS_Title_Continue, done: After(max(.05, 3.05 - elapsed), Play(bNew))).
    func startTitleGame(bNew: Bool, challenge: Bool) {
        guard let tree = titleTree, !titleLocked || titleAsking else { return }
        titleLocked = true
        if titleAsking {
            titleAsking = false
            if let p = challengeChoice { tree.removeScope(p) }
            challengeChoice = nil
            tree.setVis(nil, "ChoiceDialogDim", 1)
        }
        titleDialogue?.cancel()
        titleDialogue = nil
        if bNew { FrontEndAudio.se("DoorBell") } else { FrontEndAudio.stopBGM(3) }
        tree.play("FadeInV2", speed: 1.5, reverse: true)
        if let frame = tree.find("WB_Common_Frame") {
            tree.stop("FadeIn", scope: frame)
            tree.play("FadeOut", scope: frame)
        }
        (titleBG as? MovieView)?.pause()
        // Movie("Movie", "Event/T_PRERENDER_DOOR_OPEN", false): full-stage movie below the WB_Title tree
        // (so the title dialogue line stays above it; WB_Title's Black fades in over both after 2 s).
        if let mv = MovieView(movie: "Event/T_PRERENDER_DOOR_OPEN", loop: false) {
            mv.frame = stage.bounds
            mv.setAspectFill(true)
            mv.backgroundColor = .black
            mv.isUserInteractionEnabled = false
            stage.insertSubview(mv, belowSubview: tree)
            mv.play()
        } else if let fm = FrameMovieView(prefix: "frames_door_", fps: 2.2, loop: false) {
            fm.frame = stage.bounds
            fm.backgroundColor = .black
            fm.aspectFill = true
            stage.insertSubview(fm, belowSubview: tree)
        } else if let still = Res.shared.frames(prefix: "frames_door_").first {
            let iv = UIImageView(image: still)
            iv.frame = stage.bounds
            iv.contentMode = .scaleAspectFill
            iv.clipsToBounds = true
            stage.insertSubview(iv, belowSubview: tree)
        } else {
            dgLog("FE: PENDING ASSET Event/T_PRERENDER_DOOR_OPEN (movie + frames_door_ missing)\n")
        }
        let t0 = CACurrentMediaTime()
        // DGMenus.cpp:189 T0 = Seconds; After(2, Play("BlackIn")); TitleLine(CS_Title_NewGame |
        // CS_Title_Continue, done: After(max(.05, 3.05 - (Seconds - T0)), Play(bNew))).
        after(2.0) { [weak self, weak tree] in
            guard let self = self, let tree = tree, self.titleLocked else { return }
            tree.play("BlackIn")
        }
        let key: String
        if bNew {
            // CS_Title_NewGame: Dialogue System/SYS_NEWGAME_000 Auto:true. A new game keeps the title music.
            key = "SYS_NEWGAME_000"
        } else {
            // CS_Title_Continue: SetBGMVolume(.3, .3); PlaySE me001; pick 1/3 SYS_CONTINUE_000/010/020.
            FrontEndAudio.setBGMVolume(0.3, 0.3)
            FrontEndAudio.se("me001")
            key = ["SYS_CONTINUE_000", "SYS_CONTINUE_010", "SYS_CONTINUE_020"].randomElement() ?? "SYS_CONTINUE_000"
        }
        dgLog("FE: TitleLine \(bNew ? "CS_Title_NewGame" : "CS_Title_Continue") key=\(key)\n")
        runTitleDialogue(sysT(key), on: tree, scope: tree.find("WB_MainGame_DialogueText"), auto: true, trailingWait: 0, hideAtEnd: false) { [weak self] in
            guard let self = self else { return }
            let remain = max(0.05, 3.05 - (CACurrentMediaTime() - t0))
            self.after(remain) { [weak self] in self?.playTitleResult(bNew: bNew, challenge: challenge) }
        }
    }

    /// UDGUI::Play(bNew) after the title transition (UDGDirector::Main).
    func playTitleResult(bNew: Bool, challenge: Bool) {
        if challenge {
            // Director: bNew && G.challenge -> Next = Match (no opening comic).
            if !runPrepared {
                if !load_run(true) { native_new_challenge() }
                runPrepared = true
            }
            difficultyChosen = 1
            level = max(1, G.level)
            dgLog("FE: Play(challenge) -> Match (level=\(G.level) round=\(G.round))\n")
            startMatch(tutorial: false)
            return
        }
        if bNew {
            if !runPrepared {
                native_new_game(pendingNewDifficulty)
                runPrepared = true
            }
            level = max(1, G.level)
            dgLog("FE: Play(true) -> CS_EVENT_000_00 opening comic\n")
            showComicOpen()
            return
        }
        // Continue: !bNew -> LoadRun; if there is no run yet, start one for the chosen difficulty.
        if !runPrepared {
            let ok = load_run(false)
            if !ok {
                native_new_game(dgProgress.difficulty)
                dgLog("FE: Continue fallback NewGame diff=\(dgProgress.difficulty)\n")
            } else {
                dgLog("FE: Continue loaded run level=\(G.level) round=\(G.round) where=\(G.where_)\n")
            }
            runPrepared = true
        }
        g06LogResume("continue")
        let resumePoint = g06ClassifyResumePoint()
        if resumePoint == .search {
            dgLog("FE: Continue resume point .search (where=1) -> 3D search scene (G02/G03) is not wired into Flow; disclosed stand-in resumes the match level=\(G.level) round=\(G.round)\n")
        }
        difficultyChosen = G.difficulty
        level = max(1, G.level)
        startMatch(tutorial: false)
    }

    // MARK: UDGDifficulty modal over the title

    func openDifficulty() {
        guard let title = titleTree, diffVC == nil, settings == nil else { return }
        guard let def = WBStore.shared.screen("WB_DifficultySelect") else { return }
        let tree = WBTreeView(screen: def)
        tree.frame = stage.bounds
        title.tickPaused = true
        stage.addSubview(tree)
        // UDGDifficulty::Ready: Sel = UI()->Progress->Difficulty.
        let ctl = DifficultyController(vc: self, tree: tree, sel: dgProgress.difficulty)
        diffVC = ctl
        // UDGDifficulty::Ready: Card_Normal -> Choose(0), Card_Hard -> Choose(1)
        tree.onClick("Card_Normal") { [weak ctl] in ctl?.cardPressed(0) }
        tree.onClick("Card_Hard") { [weak ctl] in ctl?.cardPressed(1) }
        tree.onClick("YesButton") { [weak ctl] in ctl?.yesPressed() }
        tree.onClick("NoButton") { [weak ctl] in ctl?.noPressed() }
        tree.onBackSwipe = { [weak ctl] in ctl?.backPressed() }
        // HelpButton inside WB_Coin -> Tutorial(HELP_030); inside WB_GameOver_Gauge -> Tutorial(HELP_060)
        if let coin = tree.find("WB_Coin") {
            tree.button(in: coin, named: "HelpButton")?.onPress = { [weak ctl] in ctl?.helpPressed("HELP_030") }
        }
        if let gauge = tree.find("WB_GameOver_Gauge") {
            tree.button(in: gauge, named: "HelpButton")?.onPress = { [weak ctl] in ctl?.helpPressed("HELP_060") }
        }
        // WB_Common_Frame heading (SYS_SELECT_DIFFICULTY)
        if let frame = tree.find("WB_Common_Frame") { tree.play("FadeIn", scope: frame) }
        ctl.ready()
        dgLog("FE: Difficulty open progressXP=\(dgProgress.totalXP) diff=\(dgProgress.difficulty)\n")
    }
}
