import UIKit

// MARK: - G06: search dialogue hosts (WB_SharedDialogue, WB_CommonDialogue_ForSearch)
//
// DGSearch.cpp 283-305: the two locked-door messages live in the shared dialogue overlay's
// WB_ApproachMessage (TextBlock_Message = UI key; alpha moves toward 1/0 at 5/s; HitTestInvisible
// while > 0, Collapsed at 0). The front door line comes from Bar_Femme/BAR_F_NEXTBATTLE_*.
// DGSearch.cpp 446-449: ShowDialogueForSearch opens WB_CommonDialogue_ForSearch at priority 21
// with SoulsSkill/<id>_NAME / _TEXT and SoulTrickHelpButton true (SE OpenInfoPanel).
// DGMatchUI.cpp 372-386: the guide button opens UDGHelpPage Kind 9: WB_SoulTrickHelpDialog with
// SoulCards() when the soul has linked cards, else UDGSoulHelp tutorial (kind 9 / no cards).

/// DGSearch.cpp 303: front door line key ("locked" once Femme is in her room / challenge).
func g06FrontDoorLineKey(_ level: Int) -> String {
    level >= 3 ? "BAR_F_NEXTBATTLE_PHASE020_000" : "BAR_F_NEXTBATTLE_PHASE000_100"
}

func g06FrontDoorLineText(_ level: Int) -> String {
    g06T("Bar_Femme", g06FrontDoorLineKey(level))
}

// MARK: - G06SharedDialogueController (WB_SharedDialogue)

/// Priority 60 overlay hosting WB_MainGame_DialogueText for Say() lines and the WB_ApproachMessage
/// door label. The reference also hides BK and WBLetterBox; the live 3D search scene (G02/G03)
/// is not wired in Flow, so search scripts call these methods from their delegate/host.
final class G06SharedDialogueController {
    let tree: WBTreeView
    weak var host: UIView?

    private var nearDoor: CGFloat = 0
    private var desiredApproach: String = ""
    private var nearText: String = ""
    private(set) var lineShown = false
    private(set) var approachShown = false
    private(set) var closed = false

    init?(host: UIView) {
        guard let def = WBStore.shared.screen("WB_SharedDialogue") else { return nil }
        self.host = host
        self.tree = WBTreeView(screen: def)
        tree.frame = host.bounds
        tree.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(tree)
        // WB_SharedDialogue: BK / WBLetterBox stay hidden while it is the search dialogue overlay.
        tree.show("BK", false)
        tree.show("WBLetterBox", false)
        if let dt = tree.find("WB_MainGame_DialogueText") { tree.setVis(dt, 1) }
        if let am = tree.find("WB_ApproachMessage") {
            tree.setVis(am, 1)
            tree.setOpacity(am, 0)
        }
        tree.tickHandlers.append { [weak self] dt in self?.tick(dt) }
        dgLog("G06 SharedDialogue open\n")
    }

    /// UDGDialogue::Say via WB_MainGame_DialogueText (FadeIn .2 s when the widget anim resolves).
    func say(_ text: String) {
        guard !closed, let dt = tree.find("WB_MainGame_DialogueText") else { return }
        tree.setText(dt, "TextBlock_1Line", text)
        tree.setVis(dt, 3)
        tree.stop("FadeOut", scope: dt)
        if tree.animDef("FadeIn", scope: dt) != nil { tree.play("FadeIn", scope: dt) }
        lineShown = true
        dgLog("G06 SharedDialogue say len=\(text.count)\n")
    }

    /// UDGDialogue::Hush.
    func hush() {
        guard !closed, lineShown, let dt = tree.find("WB_MainGame_DialogueText") else { return }
        lineShown = false
        tree.stop("FadeIn", scope: dt)
        if tree.animDef("FadeOut", scope: dt) != nil {
            tree.play("FadeOut", scope: dt) { [weak self] in
                guard let self = self, !self.lineShown, let dt = self.tree.find("WB_MainGame_DialogueText") else { return }
                self.tree.setVis(dt, 1)
            }
        } else {
            tree.setVis(dt, 1)
        }
    }

    /// DGSearch.cpp 296-300: WB_ApproachMessage/TextBlock_Message = UI/Key, target alpha 1.
    func approach(_ key: String) {
        guard !closed, !key.isEmpty else { return }
        desiredApproach = key
    }

    /// DGSearch.cpp 298-299 with an empty Key: alpha moves back to 0 and the label collapses.
    func clearApproach() {
        desiredApproach = ""
    }

    /// Front door dialogue line (DGSearch.cpp 303): Say(Bar_Femme key) when level >= 3 / otherwise.
    @discardableResult
    func sayFrontDoorLine(level: Int) -> String {
        let text = g06FrontDoorLineText(level)
        tree.stop("FadeIn", scope: tree.find("WB_MainGame_DialogueText"))
        if let dt = tree.find("WB_MainGame_DialogueText") {
            tree.setText(dt, "TextBlock_1Line", text)
            tree.setVis(dt, 3)
        }
        lineShown = true
        dgLog("G06 SharedDialogue frontDoor key=\(g06FrontDoorLineKey(level)) level=\(level) len=\(text.count)\n")
        return text
    }

    /// DGSearch.cpp 294-301: only runs while Key is non-empty or NearDoor > 0.
    private func tick(_ dt: CGFloat) {
        guard !closed else { return }
        guard !desiredApproach.isEmpty || nearDoor > 0 else { return }
        let step = 5 * min(max(dt, 0), 0.1)
        if let am = tree.find("WB_ApproachMessage") {
            if !desiredApproach.isEmpty && desiredApproach != nearText {
                tree.setText(am, "TextBlock_Message", g06UI(desiredApproach))
            }
            let target: CGFloat = desiredApproach.isEmpty ? 0 : 1
            if nearDoor < target { nearDoor = min(target, nearDoor + step) }
            else if nearDoor > target { nearDoor = max(target, nearDoor - step) }
            tree.setOpacity(am, nearDoor)
            // ESlateVisibility::HitTestInvisible while > 0, Collapsed at 0 (port: 4 / 1).
            tree.setVis(am, nearDoor > 0 ? 4 : 1)
            approachShown = nearDoor > 0
        }
        nearText = desiredApproach
    }

    func close() {
        guard !closed else { return }
        closed = true
        tree.tickPaused = true
        tree.removeFromSuperview()
        dgLog("G06 SharedDialogue closed\n")
    }

    var isOpen: Bool { !closed }
    var view: WBTreeView { tree }
}

// MARK: - G06SearchInfoController (WB_CommonDialogue_ForSearch)

/// Priority 21 search info panel: Soul name (Text_Heading) and text (Text_Sub) from SoulsSkill.
final class G06SearchInfoController {
    let tree: WBTreeView
    weak var host: UIView?
    let atSoul: Int
    var onClose: (() -> Void)?
    private(set) var closed = false
    private var help: G06SoulTrickHelpController?
    private var tutorial: G06TutorialController?
    private var guide: WBNodeView?

    init?(host: UIView, atSoul: Int, onClose: (() -> Void)? = nil) {
        guard atSoul >= 0, atSoul < souls.count, let def = WBStore.shared.screen("WB_CommonDialogue_ForSearch") else { return nil }
        self.host = host
        self.atSoul = atSoul
        self.onClose = onClose
        self.tree = WBTreeView(screen: def)
        tree.frame = host.bounds
        tree.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(tree)
        // ShowDialogueForSearch: Heading = SoulsSkill/<SoulText(AtSoul)>_NAME, Sub = _TEXT.
        tree.setText("Text_Heading", g06SoulName(atSoul))
        tree.setText("Text_Sub", g06SoulText(atSoul))
        tree.show("SoulTrickHelpButton", true, 3)
        AudioEngine.shared.playSE("OpenInfoPanel", ui: true)
        if let gb = tree.button(named: "SoulTrickHelpButton") {
            guide = gb
            gb.onPress = { [weak self] in self?.guidePressed() }
        }
        dgLog("G06 DialogueForSearch open soul=\(atSoul) id=\(g06SoulID(atSoul)) cards=\(g06SoulCards(atSoul: atSoul))\n")
    }

    /// UDGHelp::Ready (DGMatchUI.cpp 372-386) for HelpKind 9: SoulCards() -> WB_SoulTrickHelpDialog
    /// at priority 130; with no linked cards (and no tutorial in front) -> UDGSoulHelp tutorial.
    func guidePressed() {
        guard !closed, let h = host else { return }
        let cards = g06SoulCards(atSoul: atSoul)
        if cards.isEmpty {
            guard tutorial == nil else { return }
            tutorial = g06SoulHelp(host: h, atSoul: atSoul) { [weak self] in self?.tutorial = nil }
            dgLog("G06 DialogueForSearch guide soul=\(atSoul) -> Tutorial opened=\(tutorial != nil ? 1 : 0)\n")
            return
        }
        guard help == nil else { return }
        help = G06SoulTrickHelpController(host: h, cards: cards) { [weak self] in self?.help = nil }
        dgLog("G06 DialogueForSearch guide soul=\(atSoul) -> SoulTrickHelpDialog cards=\(cards) opened=\(help != nil ? 1 : 0)\n")
    }

    /// HideDialogueForSearch / UDGUI::Close(Panel): drop the panel (and any page it opened).
    func close() {
        guard !closed else { return }
        closed = true
        help?.closeNow()
        help = nil
        tree.tickPaused = true
        tree.removeFromSuperview()
        let cb = onClose
        onClose = nil
        dgLog("G06 DialogueForSearch closed soul=\(atSoul)\n")
        cb?()
    }

    var isOpen: Bool { !closed }
    var view: WBTreeView { tree }
}
