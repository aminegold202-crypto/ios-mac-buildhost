import UIKit

// MARK: - G06: help surfaces that were unreferenced
//
// UDGHelp::Ready (DGMatchUI.cpp 372-386) opens UDGHelpPage at priority 130:
//   Kind 5 -> WB_MainGame_FamTrickHelpDialog (already implemented by U14 MatchUI.famRuleGuidePressed)
//   Kind 9 -> WB_SoulTrickHelpDialog (this file) with UDGDirector::SoulCards() (DGMatch.cpp 548-552)
//   other kinds -> UDGUI::Tutorial(Help, "HELP_<page>_TITLE"/"_TEXT") (g06ShowTutorial)
// UDGHelpPage::Tricks / Trick (DGMatchUI.cpp 396-410) lays the 4 ranks of every card into
// RankPanelBox as a row of vertical columns, scaled to min(1.25, 1840 / (789 * cards)).

/// UDGHelp::Ready page table: HELP_<page>_TITLE / _TEXT.
let g06HelpPages = ["010", "040", "000", "030", "020", "040", "050", "050", "060"]

func g06HelpKey(_ kind: Int) -> String {
    let k = max(0, min(8, kind))
    return "HELP_" + g06HelpPages[k]
}

/// UDGDirector::ActiveRule(I) (DGMatch.cpp 547): active rule in slot I (0/1), else 0.
func g06ActiveRule(_ idx: Int) -> Int {
    idx >= 0 && idx < 2 ? G.rule[idx] : 0
}

/// UDGDirector::SoulCards() (DGMatch.cpp 548-552): the cards linked to the soul in front of the
/// player (souls[AtSoul].rmask bits 0..9 -> card numbers 1..10). AtSoul is a search-position field;
/// the staged port has no search director, so callers pass the soul index explicitly.
func g06SoulCards(atSoul: Int) -> [Int] {
    guard atSoul >= 0, atSoul < souls.count else { return [] }
    var out: [Int] = []
    let mask = souls[atSoul].rmask
    for c in 0..<10 where (mask >> c) & 1 != 0 { out.append(c + 1) }
    return out
}

/// UDGDirector::SoulHelp (DGSearch.cpp 103): Tutorial with the soul's name and text.
@discardableResult
func g06SoulHelp(host: UIView, atSoul: Int, onDone: (() -> Void)? = nil) -> G06TutorialController? {
    guard atSoul >= 0, atSoul < souls.count else { return nil }
    dgLog("G06 SoulHelp soul=\(atSoul) id=\(g06SoulID(atSoul))\n")
    return g06ShowTutorial(host: host, title: g06SoulName(atSoul), body: g06SoulText(atSoul), onDone: onDone)
}

// MARK: - G06SoulTrickHelpController (WB_SoulTrickHelpDialog, UDGHelpPage Kind 9)

final class G06SoulTrickHelpController {
    let tree: WBTreeView
    weak var host: UIView?
    let cards: [Int]
    var onClose: (() -> Void)?

    private(set) var closed = false
    private var age: CGFloat = 0
    private var out: CGFloat = -1
    private var gone = false
    private var tickInstalled = false
    private var panels: [WBNodeView] = []

    init?(host: UIView, cards: [Int], onClose: (() -> Void)? = nil) {
        guard let def = WBStore.shared.screen("WB_SoulTrickHelpDialog") else { return nil }
        self.host = host
        self.cards = cards
        self.onClose = onClose
        self.tree = WBTreeView(screen: def)
        tree.frame = host.bounds
        tree.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(tree)
        ready()
    }

    /// UDGHelpPage::Ready (DGMatchUI.cpp 388).
    private func ready() {
        AudioEngine.shared.playSE("OpenInfoPanel", ui: true)
        tree.setOpacity(tree.rootView, 0)
        tree.onClick("OkButton") { [weak self] in self?.back() }
        tree.onBackSwipe = { [weak self] in self?.back() }
        if !tickInstalled {
            tickInstalled = true
            tree.tickHandlers.append { [weak self] dt in self?.tick(dt) }
        }
        tricks()
        if let ok = tree.button(named: "OkButton") { tree.focus(ok, quiet: true) }
        tree.relayout()
    }

    /// UDGHelpPage::Tricks + Trick (DGMatchUI.cpp 396-410).
    private func tricks() {
        guard let box = tree.find("RankPanelBox") else { return }
        for p in panels { p.removeDynamicFromTree() }
        panels.removeAll()
        guard !cards.isEmpty else {
            tree.relayout()
            return
        }
        if let scaleBox = tree.find("RankPanelScale") {
            let s = min(1.25, 1840.0 / (789.0 * CGFloat(cards.count)))
            tree.setProp("RankPanelScale", "UserSpecifiedScale", s)
            _ = scaleBox
        }
        let row = box.addDynamicChild(WBNode(name: "G06TrickRow", cls: "HorizontalBox", props: [:], slot: ["t": "VerticalBoxSlot"]))
        for num in cards {
            let col = row.addDynamicChild(WBNode(name: "G06TrickCol_\(num)", cls: "VerticalBox", props: [:], slot: ["t": "HorizontalBoxSlot"]))
            for r in 0..<4 {
                guard let node = WBStore.shared.component("WB_TrickList_RankPanel") else { continue }
                node.name = "G06Rank_\(num)_\(r)"
                node.slot = ["t": "VerticalBoxSlot"]
                let p = col.addDynamicChild(node)
                tree.setText(p, "NameText", g06Trick(String(format: "SYS_00TRK_%02d_00", num)) + " " + g06Trick(String(format: "SYS_00TRK_00_%02d", r + 1)))
                tree.setText(p, "DescriptionText", g06Trick(String(format: "SYS_00TRK_%02d_%02d", num, r + 1)))
                tree.setText(p, "RequiredAlcoholText", g06Fmt(g06UI("SYS_05BTN_MNU_051"), ["\(card_need(num - 1, r))"]))
                tree.setVis(p, "NewBadge", 1)
                panels.append(p)
            }
        }
        tree.relayout()
        dgLog("G06 SoulTrickHelp cards=\(cards) panels=\(panels.count) scale=\(min(1.25, 1840.0 / (789.0 * CGFloat(max(1, cards.count)))))\n")
    }

    /// UDGHelpPage::Tick1 (DGMatchUI.cpp 411-414): fade in .2 s, no answer before; fade out .2 s.
    private func tick(_ dt: CGFloat) {
        guard !gone else { return }
        let step = min(max(dt, 0), 0.1)
        if age < 0.2 {
            age += step
            tree.setOpacity(tree.rootView, min(age / 0.2, 1))
        }
        if out >= 0 {
            out += step
            tree.setOpacity(tree.rootView, max(0, 1 - out / 0.2))
            if out >= 0.2 {
                gone = true
                closed = true
                tree.tickPaused = true
                tree.removeFromSuperview()
                let cb = onClose
                onClose = nil
                dgLog("G06 SoulTrickHelp closed\n")
                cb?()
            }
        }
    }

    /// UDGHelpPage::OnBack (OkButton / hardware back).
    func back() {
        guard !gone, out < 0, age >= 0.2 else { return }
        out = 0
    }

    func handleBack() { back() }

    func closeNow() {
        guard !closed else { return }
        closed = true
        gone = true
        tree.tickPaused = true
        tree.removeFromSuperview()
        let cb = onClose
        onClose = nil
        cb?()
    }
}
