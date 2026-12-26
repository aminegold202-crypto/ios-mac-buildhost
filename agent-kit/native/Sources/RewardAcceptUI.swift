import UIKit

// MARK: - G06: WB_RewardAcceptDialogue (dormant: no attested trigger)
//
// The shipped tree (Resources/wb/WB_RewardAcceptDialogue.json, path
// Bacchus/Art/UI/SeachMode/WB_RewardAcceptDialogue) is a plain CanvasPanel dialogue:
//   Root -> DialogueBox_sub [Image], Text_Heading, Text_DescMain, Text_DescSub [TextBlocks]
// It has no buttons, no animations and no non-default properties. Its three FText values are
// design-time sample placeholders (hash keys 296452194B06DAD26DE54FA73AC980A8 /
// 8DCE7800491412A211031EB408FD95B5 / 841950EC4EB64D0AD57400B1F17EEF0C, source strings
// "サンプルダイアログ見出し１６文字" / "WWWW..."); none of them exists in Resources/text or data.
// No C++ reference, no script command in Resources/data/Scripts.json and no Resources/data file
// names or opens this widget, so there is no evidenced trigger and none is invented here.
// This controller only lets a caller (or DG_SCREEN=rewardaccept on the Mac simulator) render
// the real tree with caller-supplied strings; it stays dormant in normal play.

final class G06RewardAcceptController {
    let tree: WBTreeView
    weak var host: UIView?
    var onClose: (() -> Void)?
    private(set) var closed = false

    /// - Parameters:
    ///   - heading: Text_Heading; defaults to hidden when empty (never show the sample text).
    ///   - mainText: Text_DescMain; hidden when empty.
    ///   - subText: Text_DescSub; hidden when empty.
    init?(host: UIView, heading: String = "", mainText: String = "", subText: String = "", onClose: (() -> Void)? = nil) {
        guard let def = WBStore.shared.screen("WB_RewardAcceptDialogue") else { return nil }
        self.host = host
        self.onClose = onClose
        self.tree = WBTreeView(screen: def)
        tree.frame = host.bounds
        tree.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        if heading.isEmpty {
            tree.show("Text_Heading", false)
        } else {
            tree.setText("Text_Heading", heading)
        }
        if mainText.isEmpty {
            tree.show("Text_DescMain", false)
        } else {
            tree.setText("Text_DescMain", mainText)
        }
        if subText.isEmpty {
            tree.show("Text_DescSub", false)
        } else {
            tree.setText("Text_DescSub", subText)
        }
        tree.onBackSwipe = { [weak self] in self?.close() }
        host.addSubview(tree)
        dgLog("G06 RewardAcceptDialogue (unattested/dormant) open heading=\(heading.prefix(32)) main=\(mainText.prefix(32)) sub=\(subText.prefix(32))\n")
    }

    /// Dismisses the dialogue (back gesture or caller request; the tree has no buttons).
    func close() {
        guard !closed else { return }
        closed = true
        tree.tickPaused = true
        tree.removeFromSuperview()
        let cb = onClose
        onClose = nil
        dgLog("G06 RewardAcceptDialogue closed\n")
        cb?()
    }

    var isOpen: Bool { !closed }
    var view: WBTreeView { tree }
}
