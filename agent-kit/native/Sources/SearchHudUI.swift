import UIKit

// MARK: - G06: search-side HUD overlays (WB_SearchMode, WB_Coin, WB_SearchLevelRoundBanner, WB_MessageBlackBelt)
//
// The 3D search scene (G02 SearchSceneController) is not wired into Flow; these controllers are the
// unreferenced search-side WB screens as callable overlays for a search host/delegate (G02/G03):
//   * WB_SearchMode (UDGSearchHud, DGSearch.cpp 40, 162): priority 0 HUD holding WB_Coin (coin panel
//     slides In/Out, count-up 25 steps at .02 s, ShowChangeValue, HelpButton -> HELP_030 tutorial)
//     and WB_MainGame_DialogueText; back opens WB_GameMenu priority 50 (callback).
//   * WB_SearchLevelRoundBanner (DGSearch.cpp 438-441): priority 30, replaces previous banner,
//     Play In, 2.5 s -> Play Out, 1 s -> drop if still the current banner.
//   * WB_MessageBlackBelt (DGScript.cpp 873-880, 934): ShowBlackBelt priority 30 Play Start, drop
//     after 2.3 s; ShowDeathCall priority 57 black fill Image_23, TextBlock_38 red 57 heading,
//     opacity 0 -> smoothstep over 2.5 s + scale 1.1 -> 1 over 6 s; HideDeathCall SoftHide 1 s.

final class G06SearchHudController {
    let tree: WBTreeView
    weak var host: UIView?
    var onMenu: (() -> Void)?
    private(set) var closed = false

    // UDGCoin state (DGMenus.cpp 435-455)
    private var coinShown = false
    private var coinValue = 0
    private var coinGoal = 0
    private var coinStep = 1
    private var coinAccum: CGFloat = 0
    private var coinEndAfterSlide = false
    private(set) var messageShown = false
    private var tutorial: G06TutorialController?

    init?(host: UIView, onMenu: (() -> Void)? = nil) {
        guard let def = WBStore.shared.screen("WB_SearchMode") else { return nil }
        self.host = host
        self.onMenu = onMenu
        self.tree = WBTreeView(screen: def)
        tree.frame = host.bounds
        tree.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(tree)
        // UDGSearchHud::OnBack: UI()->Open("WB_GameMenu", 50).
        tree.onBackSwipe = { [weak self] in self?.openMenu() }
        // UDGCoin::Ready: Overlay_0 hidden; the HUD starts with the coin panel collapsed.
        if let coin = tree.find("WB_Coin") {
            tree.setVis(coin, 1)
            tree.setVis(coin, "Overlay_0", 1)
            tree.stop("ShowChangeValue", scope: coin)
        }
        if let dt = tree.find("WB_MainGame_DialogueText") { tree.setVis(dt, 1) }
        if let hb = tree.button(named: "HelpButton") {
            hb.onPress = { [weak self] in self?.helpPressed() }
        }
        // UDGCoin::Ready: Set(Progress->Coins); the panel is collapsed at ready, so this is the
        // non-animated branch (Value = N, Money_text = N).
        setCoin(dgProgress.coins, animated: false)
        tree.tickHandlers.append { [weak self] dt in self?.tick(dt) }
        dgLog("G06 SearchHud open coin=collapsed value=\(coinValue)\n")
    }

    /// UDGSearchHud::OnBack (DGSearch.cpp 40): the host opens WB_GameMenu at priority 50.
    func openMenu() {
        guard !closed else { return }
        dgLog("G06 SearchHud OnBack -> WB_GameMenu priority 50 callback=\(onMenu != nil ? 1 : 0)\n")
        if let cb = onMenu { cb() } else { dgLog("G06 SearchHud menu callback unavailable (search scene not wired)\n") }
    }

    /// UDGCoin::Ready HelpButton: UDGUI::Tutorial(Help/HELP_030_TITLE, HELP_030_TEXT).
    func helpPressed() {
        guard !closed, let h = host else { return }
        tutorial = g06ShowTutorial(host: h, table: "Help", titleKey: "HELP_030_TITLE", bodyKey: "HELP_030_TEXT")
        dgLog("G06 SearchHud coin help opened=\(tutorial != nil ? 1 : 0)\n")
    }

    private var coinView: WBNodeView? { tree.find("WB_Coin") }
    private var coinVisible: Bool {
        guard let c = coinView else { return false }
        return c.visibility != 1 && c.visibility != 2
    }

    /// UDGCoin::Slide + DGCoinPanel (DGMenus.cpp 449-455).
    func slideCoin(_ on: Bool) {
        guard !closed, let coin = coinView else { return }
        let was = coinVisible
        if on {
            if !was {
                tree.stop("ShowChangeValue", scope: coin)
                tree.setVis(coin, "Overlay_0", 1)
            }
            tree.setVis(coin, 4)   // ESlateVisibility::SelfHitTestInvisible
            coinEndAfterSlide = false
            if !coinShown || !was {
                coinShown = true
                tree.play("In", scope: coin)
            }
            return
        }
        if !coinVisible { coinShown = false; return }
        coinShown = false
        coinEndAfterSlide = coinValue != coinGoal
        if coinEndAfterSlide { return }
        tree.play("In", scope: coin, speed: 2, reverse: true) { [weak self] in
            guard let self = self, !self.coinShown, let coin = self.tree.find("WB_Coin") else { return }
            self.tree.setVis(coin, 1)
        }
    }

    /// UDGCoin::Set(int32 N, bool bAnim = true) (DGMenus.cpp 436-442).
    func setCoin(_ n: Int, animated: Bool = true) {
        guard !closed else { return }
        if animated && n == coinGoal { return }
        let by = n - coinGoal
        coinGoal = n
        guard let coin = coinView else { return }
        if !animated || !coinVisible {
            coinValue = n
            tree.setText(coin, "Money_text", "\(coinValue)")
            return
        }
        coinStep = max((abs(coinGoal - coinValue) + 24) / 25, 1)
        coinAccum = 0
        tree.setText(coin, "Money_text", "\(coinValue)")
        tree.setText(coin, "Money_text_ChangeValue", by > 0 ? "+\(by)" : "\(by)")
        tree.setVis(coin, "Overlay_0", 4)
        tree.setVis(coin, "Money_text_ChangeValue", 4)
        tree.play("ShowChangeValue", scope: coin)
        dgLog("G06 SearchHud coin set goal=\(coinGoal) from=\(coinValue) step=\(coinStep)\n")
    }

    /// UDGCoin::Tick1 (DGMenus.cpp 443-448): one step per .02 s, Update anim, slide out when due.
    private func tick(_ dt: CGFloat) {
        guard !closed, coinValue != coinGoal, let coin = coinView else { return }
        coinAccum += min(max(dt, 0), 0.1)
        var changed = false
        while coinAccum >= 0.02 && coinValue != coinGoal {
            coinAccum -= 0.02
            if coinValue < coinGoal { coinValue = min(coinGoal, coinValue + coinStep) }
            else { coinValue = max(coinGoal, coinValue - coinStep) }
            changed = true
        }
        if changed {
            tree.setText(coin, "Money_text", "\(coinValue)")
            tree.play("Update", scope: coin)
            if coinValue == coinGoal && coinEndAfterSlide { slideCoin(false) }
        }
    }

    /// WB_SearchMode's WB_MainGame_DialogueText with the screen anim FadeInMessage (.2 s).
    func showMessage(_ text: String) {
        guard !closed, let dt = tree.find("WB_MainGame_DialogueText") else { return }
        tree.setText(dt, "TextBlock_1Line", text)
        tree.setVis(dt, 3)
        if tree.animDef("FadeInMessage", scope: nil) != nil { tree.play("FadeInMessage") }
        messageShown = true
    }

    func hideMessage() {
        guard !closed, let dt = tree.find("WB_MainGame_DialogueText") else { return }
        messageShown = false
        tree.stop("FadeInMessage")
        tree.setVis(dt, 1)
    }

    func close() {
        guard !closed else { return }
        closed = true
        tree.tickPaused = true
        tree.removeFromSuperview()
        dgLog("G06 SearchHud closed\n")
    }

    var isOpen: Bool { !closed }
    var view: WBTreeView { tree }
}

// MARK: - G06SearchBannerController (WB_SearchLevelRoundBanner)

final class G06SearchBannerController {
    private(set) static var current: G06SearchBannerController?
    let tree: WBTreeView
    weak var host: UIView?
    private(set) var dropped = false
    private var elapsed: CGFloat = 0
    private var outStarted = false

    /// DGSearch.cpp 438-441 ShowLevelRoundBanner: Drop the previous Extra["Banner"], open
    /// WB_SearchLevelRoundBanner at priority 30, Play In, 2.5 s later Play Out, 1 s later drop when
    /// it is still the current banner.
    @discardableResult
    static func show(host: UIView, level: Int, round: Int) -> G06SearchBannerController? {
        G06SearchBannerController(host: host, level: level, round: round)
    }

    init?(host: UIView, level: Int, round: Int) {
        guard let def = WBStore.shared.screen("WB_SearchLevelRoundBanner") else { return nil }
        G06SearchBannerController.current?.drop()
        self.host = host
        self.tree = WBTreeView(screen: def)
        tree.frame = host.bounds
        tree.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(tree)
        // The In/Out RenderOpacity tracks target "WB_SearchLevelRoundBanner"; WBTreeView.pose
        // resolves that root-widget name to rootView (see WBView.pose).
        G06SearchBannerController.current = self
        tree.setText("TextBlock_Level", matchFormat(uiT("SYS_05BTN_TURN_000"), level))
        tree.setText("TextBlock_Round", matchFormat(uiT("SYS_05BTN_TURN_010"), round))
        tree.play("In")
        tree.tickHandlers.append { [weak self] dt in self?.tick(dt) }
        dgLog("G06 Banner show level=\(level) round=\(round)\n")
    }

    private func tick(_ dt: CGFloat) {
        guard !dropped else { return }
        elapsed += min(max(dt, 0), 0.1)
        if !outStarted && elapsed >= 2.5 {
            outStarted = true
            tree.play("Out")
        }
        if elapsed >= 3.5 && G06SearchBannerController.current === self {
            dgLog("G06 Banner hidden\n")
            drop()
        }
    }

    func drop() {
        guard !dropped else { return }
        dropped = true
        tree.tickPaused = true
        tree.removeFromSuperview()
        if G06SearchBannerController.current === self { G06SearchBannerController.current = nil }
    }

    var isOpen: Bool { !dropped }
    var view: WBTreeView { tree }
}

// MARK: - G06BlackBeltController (WB_MessageBlackBelt)

final class G06BlackBeltController {
    private(set) static var currentDeath: G06BlackBeltController?

    let tree: WBTreeView
    weak var host: UIView?
    let isDeath: Bool
    private(set) var dropped = false
    private var elapsed: CGFloat = 0
    private var deathT: CGFloat = 0
    private var fadeOut: CGFloat = -1
    private var fadeOutSeconds: CGFloat = 1

    /// DGScript.cpp 934 ShowBlackBelt: Overlay("WB_MessageBlackBelt", 30), TextBlock_38 = Text,
    /// Play Start, wait 2.3 s, Drop.
    @discardableResult
    static func showBlackBelt(host: UIView, text: String) -> G06BlackBeltController? {
        G06BlackBeltController(host: host, beltText: text)
    }

    private init?(host: UIView, beltText: String) {
        guard let def = WBStore.shared.screen("WB_MessageBlackBelt") else { return nil }
        self.host = host
        self.isDeath = false
        self.tree = WBTreeView(screen: def)
        tree.frame = host.bounds
        tree.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(tree)
        tree.setText("TextBlock_38", beltText)
        tree.play("Start")
        tree.tickHandlers.append { [weak self] dt in self?.tick(dt) }
        dgLog("G06 BlackBelt show len=\(beltText.count)\n")
    }

    /// DGScript.cpp 873-879 ShowDeathCall: Overlay("WB_MessageBlackBelt", 57), TextBlock_38 =
    /// Text; Image_23 brush = black fill aligned fill/fill; TextBlock_38 font Font_Heading 57
    /// "Main" LetterSpacing 150, red, RenderOpacity 0; PlaySE(sound); text fades in over 2.5 s
    /// (smoothstep) and scales 1 + .1 * (1 - G1^3), G1 = 1 - clamp(DeathT / 6).
    @discardableResult
    static func showDeathCall(host: UIView, text: String, sound: String = "") -> G06BlackBeltController? {
        G06BlackBeltController(host: host, deathText: text, sound: sound)
    }

    private init?(host: UIView, deathText: String, sound: String) {
        guard let def = WBStore.shared.screen("WB_MessageBlackBelt") else { return nil }
        G06BlackBeltController.currentDeath?.drop()
        self.host = host
        self.isDeath = true
        self.tree = WBTreeView(screen: def)
        tree.frame = host.bounds
        tree.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(tree)
        tree.setText("TextBlock_38", deathText)
        if let img = tree.find("Image_23") {
            // Background; the only one there is goes without the band: black solid fill, H/VAlign_Fill.
            let blackFill: JObj = ["DrawAs": 3, "ImageType": 1,
                                   "TintColor": ["SpecifiedColor": [0.0, 0.0, 0.0, 1.0]]]
            img.node.props["Brush"] = blackFill
            if var sl = img.node.slot {
                sl["HorizontalAlignment"] = 0
                sl["VerticalAlignment"] = 0
                img.node.slot = sl
            }
            img.setNeedsDisplay()
        }
        if let b = tree.find("TextBlock_38") {
            let headingFont: JObj = ["FontObject": "Font_Heading", "Size": 57.0,
                                     "TypefaceFontName": "Main", "LetterSpacing": 150.0]
            b.node.props["Font"] = headingFont
            b.node.props["ColorAndOpacity"] = ["SpecifiedColor": [1.0, 0.0, 0.0, 1.0]]
            b.dynamicText = deathText
            tree.setOpacity(b, 0)
            b.setNeedsDisplay()
        }
        if !sound.isEmpty { AudioEngine.shared.playSE(sound, ui: true) }
        tree.tickHandlers.append { [weak self] dt in self?.tick(dt) }
        G06BlackBeltController.currentDeath = self
        dgLog("G06 DeathCall show len=\(deathText.count) sound=\(sound.isEmpty ? "-" : sound)\n")
    }

    /// DGScript.cpp 880 HideDeathCall: Extra.Remove("Death"); SoftHide(*S, FadeSeconds = 1).
    static func hideDeathCall(fadeSeconds: CGFloat = 1) {
        guard let c = currentDeath else { return }
        currentDeath = nil
        c.softHide(fadeSeconds)
        dgLog("G06 DeathCall hide fade=\(fadeSeconds)\n")
    }

    /// SoftHide (DGScript.cpp 376-380, 381-388): Lerp(From = current opacity, 0, T / L), drop at end.
    private func softHide(_ seconds: CGFloat) {
        fadeOut = 0
        fadeOutSeconds = max(0.01, seconds)
    }

    private func tick(_ dt: CGFloat) {
        guard !dropped else { return }
        let step = min(max(dt, 0), 0.1)
        if !isDeath {
            // ShowBlackBelt: ScriptWait(2.3) then Drop.
            elapsed += step
            if elapsed >= 2.3 { drop() }
            return
        }
        if fadeOut >= 0 {
            fadeOut += step
            let a = max(0, 1 - fadeOut / fadeOutSeconds)
            tree.setOpacity(tree.rootView, a)
            if fadeOut >= fadeOutSeconds { drop() }
            return
        }
        guard let b = tree.find("TextBlock_38") else { return }
        deathT += step
        // UDGDirector::SoftTick DeathText: K = clamp(DeathT / 2.5, 0, 1), G1 = 1 - clamp(DeathT / 6, 0, 1).
        let k = max(0, min(1, deathT / 2.5))
        let g1 = 1 - max(0, min(1, deathT / 6))
        let s = 1 + 0.1 * (1 - g1 * g1 * g1)
        b.rt.scale = CGPoint(x: s, y: s)
        b.animOpacity = k * k * (3 - 2 * k)
        b.applyVisual()
    }

    func drop() {
        guard !dropped else { return }
        dropped = true
        tree.tickPaused = true
        tree.removeFromSuperview()
        if G06BlackBeltController.currentDeath === self { G06BlackBeltController.currentDeath = nil }
        dgLog("G06 BlackBelt dropped death=\(isDeath ? 1 : 0)\n")
    }

    var isOpen: Bool { !dropped }
    var view: WBTreeView { tree }
}
