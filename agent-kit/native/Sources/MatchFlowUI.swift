import UIKit

// MARK: - WB_Choise (UDGChoice in DGMatchUI.cpp)

/// Two-hand choice dialog: left = keep / change (bLeftKeeps), right = accept / lock in.
final class MatchChoiceController {
    weak var host: WBTreeView?
    private(set) var scope: WBNodeView?
    var onPick: ((Bool) -> Void)?
    var onFast: (() -> Void)?
    var log: ((String) -> Void)?
    var leftKeeps = true
    private var bDone = false
    private var gen = 0
    private var timers: [DispatchWorkItem] = []
    private var prevFocusSide: Bool? = nil   // OnFocusGained/OnFocusLost -> Look(side, on)
    private var savedFocusHandler: ((WBNodeView?) -> Void)? = nil
    private var inputEnabled = true          // UDGScreen::SetIsEnabled (root gate, not per-hand cost gate)

    var isOpen: Bool { scope != nil }

    deinit { cancelTimers() }

    private func after(_ delay: Double, _ fn: @escaping () -> Void) {
        let g = gen
        let item = DispatchWorkItem { [weak self] in
            // G14: a choice animation timer that comes due while inactive/background/interrupted
            // waits for resume (the open scope is still checked at run time).
            PlatformLifecycle.shared.whenResumed {
                guard let self = self, self.gen == g, self.scope != nil else { return }
                fn()
            }
        }
        timers.append(item)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }

    private func cancelTimers() {
        gen += 1
        for t in timers { t.cancel() }
        timers.removeAll()
    }

    // MARK: present / close (UDGChoice::Ready is run once; Set/side re-run for every reroll)

    @discardableResult
    func present(left: String, right: String, leftCost: Int = -1, rightCost: Int = -1) -> Bool {
        guard let h = host else { return false }
        if scope == nil {
            cancelTimers()
            guard let s = h.addComponent("WB_Choise") else { return false }
            scope = s
            bDone = false
            inputEnabled = true
            prevFocusSide = nil
            savedFocusHandler = h.onFocusChange
            h.onFocusChange = { [weak self] btn in self?.focusChanged(btn) }
            h.setVis(s, "HandCheckButton", 1)
            if let bl = h.button(in: s, named: "NavButtonLeft") {
                bl.needsFocusFirst = true   // UDGButton::bDrops: first tap focuses, next takes it
                bl.onPress = { [weak self] in self?.pressed(false) }
            }
            if let br = h.button(in: s, named: "NavButtonRight") {
                br.needsFocusFirst = true
                br.onPress = { [weak self] in self?.pressed(true) }
            }
            h.play("FadeIn", scope: s)
        }
        setChoice(left: left, right: right, leftCost: leftCost, rightCost: rightCost)
        return true
    }

    /// UDGChoice::Set: re-run both sides (texts, coin gates, visibility).
    func setChoice(left: String, right: String, leftCost: Int = -1, rightCost: Int = -1) {
        guard scope != nil else { return }
        side(false, left, leftCost)
        side(true, right, rightCost)
    }

    /// UDGChoice::Side
    private func side(_ right: Bool, _ text: String, _ cost: Int) {
        guard let h = host, let s = scope else { return }
        let S = right ? "Right" : "Left"
        let isOn = !text.isEmpty
        h.setVis(s, "Root_Hand_" + S, isOn ? 4 : 1)
        h.setVis(s, "Hand_" + (right ? "R" : "L"), isOn ? 3 : 1)
        if !isOn { return }
        let lines = text.components(separatedBy: "\n").count
        let imgIdx = cost >= 0 ? 1 : max(0, min(2, lines - 1))
        h.setSwitcher(s, "WidgetSwitcher_Image_" + S, imgIdx)
        h.setSwitcher(s, "WidgetSwitcher_Text_" + S, cost >= 0 ? 1 : 0)
        h.setText(s, "TextBox_" + S, text)
        h.setText(s, "TextBox_UseCoin_\(S)_00", text)
        h.setText(s, "TextBox_UseCoin_\(S)_01", "\(max(cost, 0))")
        let can = cost < 0 || G.coins >= cost
        h.setEnabled(h.button(in: s, named: right ? "NavButtonRight" : "NavButtonLeft"), can)
        for x in ["WidgetSwitcher_Text_", "WidgetSwitcher_Image_"] {
            if let p = h.find(s, x + S) { h.setOpacity(p, can ? 1 : 0.7) }
        }
    }

    /// UDGChoice::Look: hand focus image + focus slide animation + coin text colour.
    /// Asset paths carry the flattened manifest suffix `_Dup_0` (both focus textures exist as _dup_0/_dup_1).
    private func look(_ right: Bool, _ on: Bool) {
        guard let h = host, let s = scope, !bDone else { return }
        let S = right ? "Right" : "Left"
        h.play("Focus_Hand" + S, scope: s, reverse: !on)
        let obi = "/Game/Bacchus/Art/UI/Daialogue/Bacchus_GUI_06_HandUI_OK-Cancel"
        for i in 1...2 {
            let asset: String
            if on {
                asset = "\(obi)-02_Focus_psd/Bacchus_GUI_06_HandUI_OK-Cancel-02_Focus_Hand_focus_obi_\(i)W_Dup_0"
            } else if right {
                asset = "\(obi)-01_normal_psd/Bacchus_GUI_06_HandUI_OK-Cancel-01_normal_Hand_normal_obi_\(i)W_Dup_\(i == 1 ? 0 : 1)"
            } else {
                asset = "\(obi)-01_normal_psd/Bacchus_GUI_06_HandUI_OK-Cancel-01_normal_Hand_normal_obi_\(i)W_Dup_\(i == 1 ? 1 : 0)"
            }
            h.setImage(s, "Obi_\(S)_\(i)W", asset, keepSize: true)
        }
        let col = on ? DGColor(r: 0.0097, g: 0.007, b: 0.0097, a: 1) : DGColor(r: 1, g: 0, b: 0.1022, a: 1)
        h.setColor(s, "TextBox_UseCoin_\(S)_01", col)
    }

    /// NavButtonLeft/Right OnFocusGained/OnFocusLost.
    private func focusChanged(_ btn: WBNodeView?) {
        guard let h = host, let s = scope else { savedFocusHandler?(btn); return }
        let left = h.find(s, "NavButtonLeft")
        let right = h.find(s, "NavButtonRight")
        var sideNow: Bool? = nil
        if let b = btn {
            if b === left { sideNow = false } else if b === right { sideNow = true }
        }
        if prevFocusSide != sideNow {
            if let old = prevFocusSide { look(old, false) }
            prevFocusSide = sideNow
            if let new = sideNow {
                look(new, true)
                if inputEnabled { log?("Match: SE FocusHand \(new ? "Right" : "Left")\n") }
            }
        }
        savedFocusHandler?(btn)
    }

    /// UDGScreen::SetIsEnabled on the choice root: gates interaction without overriding each hand's
    /// `can` gate set by Side().
    func setEnabled(_ en: Bool) {
        inputEnabled = en
    }

    func showHandCheck(_ show: Bool) {
        guard let h = host, let s = scope else { return }
        h.setVis(s, "HandCheckButton", show ? 3 : 1)
    }

    func handCheckButton() -> WBNodeView? {
        guard let h = host, let s = scope else { return nil }
        return h.button(in: s, named: "HandCheckButton")
    }

    func firstFocus() -> WBNodeView? {
        guard let h = host, let s = scope else { return nil }
        return h.button(in: s, named: "NavButtonRight")
    }

    /// Testing hook: same path as a hand press (NavButtonLeft/Right -> Pressed).
    func simulatePress(_ right: Bool) {
        pressed(right)
    }

    /// UDGChoice::Pressed (U->SE(ClickHand) then the hand animation/beat).
    private func pressed(_ right: Bool) {
        guard let h = host, let s = scope, !bDone, inputEnabled else { return }
        log?("Match: SE ClickHand \(right ? "Right" : "Left")\n")
        if right {
            bDone = true
            if let hr = h.find(s, "Hand_R") { h.handChangeView(hr, "Choise_Yes", loop: false) }
            h.play("Yes", scope: s)
            onFast?()
            let cb = onPick
            after(0.3) { [weak self] in
                AudioEngine.shared.playSE("ClickRightHand2", ui: true)
                self?.log?("Match: SE ClickRightHand2\n")
            }
            after(0.8) { cb?(true) }
            return
        }
        if let l = h.find(s, "Hand_L") { h.applyTransform(l, scale: CGPoint(x: 1, y: 1)) }
        after(0.25) { [weak self] in
            AudioEngine.shared.playSE("ClickLeftHand2", ui: true)
            self?.log?("Match: SE ClickLeftHand2\n")
        }
        let cb = onPick
        if leftKeeps {
            h.play("No_Loop", scope: s)
            cb?(false)
            if let l = h.find(s, "Hand_L") {
                h.handChangeView(l, "Choise_No", loop: false) { [weak self, weak h, weak l] in
                    guard let self = self, self.scope != nil, let h = h, let l = l else { return }
                    h.applyTransform(l, scale: CGPoint(x: -1, y: 1))
                    h.handChangeView(l, "Choise_Wait", loop: true)
                }
            }
        } else {
            bDone = true
            h.play("No", scope: s)
            if let l = h.find(s, "Hand_L") { h.handChangeView(l, "Choise_No", loop: false) }
            after(0.8) { cb?(false) }
        }
    }

    func close() {
        cancelTimers()
        if let h = host, let s = scope {
            let focusInside = h.focusedButton.map { $0.isScopeDescendant(of: s) } ?? false
            h.onFocusChange = savedFocusHandler
            savedFocusHandler = nil
            h.removeScope(s)
            if focusInside { h.focus(nil, quiet: true) }
        }
        scope = nil
        onPick = nil
        onFast = nil
        bDone = false
        prevFocusSide = nil
        inputEnabled = true
    }
}

// MARK: - WB_MainGame_RunSkill (UDGDirector::FrontFilm / SkillMovie)

/// Trick / skill film overlay (UDGDirector::FrontFilm / SkillMovie). The shipped original plays a video file
/// from the pak media; that media is not part of the extracted data set, so the card film uses the card's own
/// art as a stand-in (logged). The widget tree, visibility, card Back button and Fade/Start/Finish animation
/// lifecycle follow DGMatch.cpp FrontFilm.
final class MatchFilmController {
    weak var host: WBTreeView?
    private(set) var scope: WBNodeView?
    private var cancelTree: WBTreeView?
    private var art: UIImageView?
    private var timers: [DispatchWorkItem] = []
    private var gen = 0
    private var onDone: ((Bool) -> Void)?
    /// MatchUI.filmFade: UDGDirector::Film0 (black transition layer below the HUD).
    var onFilmFade: ((CGFloat, Double) -> Void)?
    private(set) var cancelledBack = false
    private var ended = false
    var isOpen: Bool { scope != nil }

    init(host: WBTreeView) { self.host = host }

    deinit { cancelTimers() }

    private func after(_ delay: Double, _ fn: @escaping () -> Void) {
        let g = gen
        let item = DispatchWorkItem { [weak self] in
            // G14: a film timer that comes due while inactive/background/interrupted waits for resume.
            PlatformLifecycle.shared.whenResumed {
                guard let self = self, self.gen == g, !self.ended, self.scope != nil else { return }
                fn()
            }
        }
        timers.append(item)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }

    private func cancelTimers() {
        gen += 1
        for t in timers { t.cancel() }
        timers.removeAll()
    }

    func present(card: MatchCardVM?, bCard: Bool, total: Double = 0.9, soulSkip: Bool = false, done: @escaping (Bool) -> Void) {
        guard let h = host else { done(false); return }
        if scope != nil { cancelForExit() }
        cancelTimers()
        let v = h.addComponent("WB_MainGame_RunSkill")
        scope = v
        cancelledBack = false
        ended = false
        onDone = done
        // Original: Overlay("WB_MainGame_RunSkill", 30); MovieBackScaleBox/MovieDialogue hidden.
        // Non-card FrontFilm with bSkip returns before opening the overlay; SoulSkip hides SkipButton.
        let len: Double = bCard ? max(total, 0.35) : 0.25
        let half = len * 0.75
        let endAt: Double = dgFast ? (bCard ? max(total, 0.35) : 0.25) : half + 0.94
        if let v = v {
            h.setVis(v, "MovieBackScaleBox", 1)
            h.setVis(v, "MovieDialogue", 1)
            // Image (the movie) stays hidden until the movie is open.
            h.setVis(v, "Image", 1)
            if !bCard && soulSkip { h.setVis(v, "SkipButton", 1) }
            h.button(in: v, named: "SkipButton")?.onPress = { [weak self] in
                self?.endFilm(byButton: true, back: false)
            }
            if bCard {
                // A card's film comes out of black (BCS_TrickMovieFadeSubsystem): HitTestInvisible, opacity 1.
                h.setVis(v, "DarkFade", 3)
                if let df = h.find(v, "DarkFade") { h.setOpacity(df, 1) }
                // TrickCancelButton (-190, -170) beside Skip: SkipButton slot padding Right 190+240, Bottom 170.
                if let sk = h.find(v, "SkipButton") {
                    var slot = sk.node.slot ?? [:]
                    var pad = asDict(slot["Padding"]) ?? [:]
                    pad["Right"] = 430.0
                    pad["Bottom"] = 170.0
                    slot["Padding"] = pad
                    sk.node.slot = slot
                }
                if let c = card, let img = Res.shared.image(asset: c.icon) {
                    let iv = UIImageView(image: img)
                    iv.contentMode = .scaleAspectFit
                    iv.frame = CGRect(x: 735, y: 150, width: 450, height: 800)
                    iv.isUserInteractionEnabled = false
                    // Stand-in for the movie Image (which sits below DarkFade and SkipButton in the widget tree).
                    if let df = h.find(v, "DarkFade"), df.superview === v {
                        v.insertSubview(iv, belowSubview: df)
                    } else {
                        v.addSubview(iv)
                    }
                    art = iv
                }
                if let node = WBStore.shared.component("WB_Common_TrickCancelButton") {
                    let t = WBTreeView(component: node)
                    t.frame = CGRect(x: 1510, y: 850, width: 220, height: 60)
                    h.addSubview(t)
                    cancelTree = t
                    t.button(named: "SkipButton")?.onPress = { [weak self] in
                        self?.endFilm(byButton: true, back: true)
                    }
                }
            }
            h.relayout()
            // Stand-in media is open at once (MP_MainGame_Runskill / Player/T_PLAYER_*.mp4 not in package).
            // Original on open: Show(Image, true, HitTestInvisible); Play("Fade"); Play("Start", nullptr, 3/Len); Film0.To(0,0).
            h.setVis(v, "Image", 3)
            h.play("Fade", scope: v)
            h.play("Start", scope: v, speed: CGFloat(3.0 / len))
            onFilmFade?(0, 0)
        }
        // At 75% of the movie: Play("Finish"); ends at Half + .94 (DG_INSTANT keeps the old short stand-in time).
        after(half) { [weak self] in
            guard let self = self, let h = self.host, let s = self.scope, !self.ended else { return }
            h.play("Finish", scope: s)
        }
        after(endAt) { [weak self] in self?.endFilm(byButton: false, back: false) }
        dgLog("Match: film \(bCard ? "card" : "skill") \(card?.title ?? "") stand-in len=\(String(format: "%.2f", len)) half=\(String(format: "%.2f", half)) end=\(String(format: "%.2f", endAt)) (video media not extracted; WB_MainGame_RunSkill Fade/Start/Finish)\n")
    }

    /// bEnd / bCardBack path of FrontFilm (SkipButton or WB_Common_TrickCancelButton Back).
    private func endFilm(byButton: Bool, back: Bool) {
        guard !ended, scope != nil else { return }
        ended = true
        if back { cancelledBack = true }
        cancelTimers()
        // Original tail: bBlack = !bEnd && !bSkip; Film0.C = black; Film0.To(1, bBlack ? .03 : .25); await .05/.25; Drop(Skill).
        let bBlack = !byButton
        let dur: Double = bBlack ? 0.03 : 0.25
        onFilmFade?(1, dur)
        let item = DispatchWorkItem { [weak self] in
            // G14: the post-fade drop holds while the app is away and runs on resume.
            PlatformLifecycle.shared.whenResumed {
                guard let self = self, self.scope != nil else { return }
                self.dropAndDone()
            }
        }
        timers.append(item)
        DispatchQueue.main.asyncAfter(deadline: .now() + (bBlack ? 0.05 : 0.25), execute: item)
    }

    private func dropAndDone() {
        cancelTimers()
        art?.removeFromSuperview(); art = nil
        cancelTree?.removeFromSuperview(); cancelTree = nil
        if let h = host, let s = scope { h.removeScope(s) }
        scope = nil
        let cb = onDone
        onDone = nil
        onFilmFade = nil
        cb?(cancelledBack)
    }

    func cancelForExit() {
        ended = true
        cancelTimers()
        art?.removeFromSuperview(); art = nil
        cancelTree?.removeFromSuperview(); cancelTree = nil
        if let h = host, let s = scope { h.removeScope(s) }
        scope = nil
        onDone = nil
        onFilmFade = nil
    }
}

// MARK: - WB_CoinFlip / WB_CoinFlipResult (Heaven or Hell card)

final class MatchCoinFlipController {
    weak var host: WBTreeView?
    private var flipScope: WBNodeView?
    private var resultScope: WBNodeView?
    private var timer: Timer?
    private var stopGen = 0
    private var elapsed: CFTimeInterval = 0
    private var last: CFTimeInterval = 0
    private var speed: Double = 24
    private var frame = 0
    private var hit = false
    private var autoStop = true
    private var onDone: ((Bool) -> Void)?
    private static let seq = ["t_coinflip_a_0001", "t_coinflip_a_0003", "t_coinflip_a_0004", "t_coinflip_a_0006",
                              "t_coinflip_a_0007", "t_coinflip_a_0009", "t_coinflip_a_0010", "t_coinflip_a_0012",
                              "t_coinflip_a_0013", "t_coinflip_a_0015", "t_coinflip_a_0016", "t_coinflip_a_0018"]

    init(host: WBTreeView) { self.host = host }

    /// WB_PaperFlipbook is an embedded component: WBStore.expand renames its root from
    /// `Image_Flipbook` to the instance node name `WB_PaperFlipbook_C_0`.
    private func flipbookNode(_ v: WBNodeView) -> WBNodeView? {
        guard let h = host else { return nil }
        return h.find(v, "WB_PaperFlipbook_C_0") ?? h.find(v, "Image_Flipbook")
    }

    /// Returns true when the coin lands on its front (water); back is Hellspirytus.
    func flip(rank: Int, onDone: @escaping (Bool) -> Void) {
        // Drop any previous flip/result overlay, timer, and delayed callback before (re)starting.
        timer?.invalidate(); timer = nil
        stopGen += 1
        if let h = host {
            if let r = resultScope { h.removeScope(r) }
            if let v = flipScope { h.removeScope(v) }
        }
        resultScope = nil
        flipScope = nil
        self.onDone = nil
        guard let h = host else { onDone(true); return }
        self.onDone = onDone
        autoStop = ProcessInfo.processInfo.environment["DG_NOAUTO"] == nil
        let sp: [Double] = [60, 40, 24, 12]
        speed = sp[rank & 3]
        let g = stopGen
        hit = false; elapsed = 0; last = CACurrentMediaTime(); frame = 0
        guard let v = h.addComponent("WB_CoinFlip") else {
            dgLog("Match: coin flip widget missing WB_CoinFlip -> front\n")
            self.onDone = nil
            onDone(true)
            return
        }
        flipScope = v
        if let b = h.button(in: v, named: "Button_24") {
            b.onPress = { [weak self] in self?.hit = true }
            h.focus(b, quiet: true)
        }
        tickFrame(g)
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] t in
            guard let self = self, let v = self.flipScope else { t.invalidate(); return }
            let now = CACurrentMediaTime()
            // G14: the flip freezes with the rest of the match while the app is away; no elapsed advance.
            if PlatformLifecycle.shared.suspended { self.last = now; return }
            let dt = now - self.last
            self.last = now
            self.elapsed += dt
            let f = Int(self.elapsed * self.speed) % 18
            if f != self.frame {
                self.frame = f
                let k = min(Self.seq.count - 1, Int((Double(f) + 0.5) / 18.0 * Double(Self.seq.count)))
                if let img = self.flipbookNode(v) {
                    var brush = asDict(img.node.props["Brush"]) ?? [:]
                    brush["ResourceObject"] = Self.seq[k]
                    if let im = Res.shared.image(asset: Self.seq[k]) { brush["ImageSize"] = [im.size.width, im.size.height] }
                    img.node.props["Brush"] = brush
                    img.setNeedsDisplay()
                }
            }
            if self.hit || (self.autoStop && self.elapsed > 0.5) { self.stop() }
        }
    }

    private func tickFrame(_ g: Int) {
        guard let v = flipScope, let img = flipbookNode(v) else { return }
        var brush = asDict(img.node.props["Brush"]) ?? [:]
        brush["ResourceObject"] = Self.seq[0]
        if let im = Res.shared.image(asset: Self.seq[0]) { brush["ImageSize"] = [im.size.width, im.size.height] }
        img.node.props["Brush"] = brush
        img.setNeedsDisplay()
    }

    private func stop() {
        timer?.invalidate(); timer = nil
        guard let h = host, let v = flipScope else { return }
        let front = frame + 1 <= 5 || frame + 1 >= 15
        dgLog("Match: SE Cointoss_Decided\n")
        h.removeScope(v)
        flipScope = nil
        // DGMatch.cpp:307 Cointoss_Decided when the coin stops (front = Water, back = Hellspirytus).
        AudioEngine.shared.playSE("Cointoss_Decided", ui: true)
        let r = h.addComponent("WB_CoinFlipResult")
        resultScope = r
        if let r = r {
            h.setImage(r, "Image_Coin", front ? "t_coinflip_i_typea" : "t_coinflip_i_typeb")
            h.play("Start", scope: r)
        }
        dgLog("Match: coin stopped frame=\(frame + 1) front=\(front)\n")
        let cb = onDone
        let g = stopGen
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            PlatformLifecycle.shared.whenResumed {
                guard let self = self, self.stopGen == g else { return }
                if let h = self.host, let r = self.resultScope { h.removeScope(r) }
                self.resultScope = nil
                self.onDone = nil
                cb?(front)
            }
        }
    }

    func cancelForExit() {
        stopGen += 1
        timer?.invalidate(); timer = nil
        if let h = host {
            if let r = resultScope { h.removeScope(r) }
        }
        if let h = host, let v = flipScope { h.removeScope(v) }
        resultScope = nil
        flipScope = nil
        onDone = nil
    }
}
