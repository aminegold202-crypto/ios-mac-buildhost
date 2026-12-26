import UIKit

// MARK: - G06: WB_ChoiseSimple (title challenge dialog, DGScript.cpp Ask, UDGChoiceSimple)
//
// WB_ChoiseSimple = CanvasPanel_25/ChoicePanel [VerticalBox]. Each option is a WB_ChoiseSimpleButton
// (SizeBox_0/NavButton[UINavButtonBase]/NavText) added to the VerticalBox with slot padding
// Top/Bottom 8. Title dialog (DGMenus.cpp 165-176): NavButton SoundClick ClickButton_Important,
// SoundFocus FocusButton, focus option 0 quiet, open priority 120. Ask (DGScript.cpp 702-714):
// optional "BarDrink" help row (Overlay Row_I { Opt_I WB_ChoiseSimpleButton, Help_I WB_Guide_Button
// HelpKind 7 scale .8 padding Right -120 align 3/2 }). The guide on a non-help-page row opens
// UDGUI::Tutorial(Help, HELP_<page>_TITLE/_TEXT) (DGMatchUI.cpp 372-386).

final class G06ChoiceSimpleController {
    let tree: WBTreeView
    weak var host: UIView?
    let count: Int
    var onPick: ((Int) -> Void)?
    private(set) var closed = false
    private var buttons: [WBNodeView] = []
    private var guideButtons: [WBNodeView] = []
    private var tutorial: G06TutorialController?

    /// - Parameters:
    ///   - options: NavText of each WB_ChoiseSimpleButton, top to bottom.
    ///   - help: optional per-option help tag; "BarDrink" gives that option the ? guide row
    ///     (DGScript.cpp 707-711); any other value is ignored like the reference.
    ///   - onPick: called with the 0-based option index after the chooser closed itself.
    init?(host: UIView, options: [String], help: [String] = [],
          focusSound: String = "FocusButton", clickSound: String = "ClickButton_Important",
          onPick: @escaping (Int) -> Void) {
        guard let def = WBStore.shared.screen("WB_ChoiseSimple") else { return nil }
        self.host = host
        self.count = options.count
        self.onPick = onPick
        self.tree = WBTreeView(screen: def)
        tree.frame = host.bounds
        tree.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(tree)
        guard let panel = tree.find("ChoicePanel") else {
            tree.removeFromSuperview()
            return nil
        }
        var firstNav: WBNodeView? = nil
        for (i, label) in options.enumerated() {
            let rowHelp = help.indices.contains(i) && help[i] == "BarDrink"
            var btn: WBNodeView? = nil
            if rowHelp {
                // Row_I [Overlay] slot VerticalBoxSlot Padding(0, 8):
                //   Opt_I [WB_ChoiseSimpleButton] OverlaySlot
                //   Help_I [WB_Guide_Button] OverlaySlot Padding Right -120, align 3/2, scale .8, HelpKind 7
                let row = panel.addDynamicChild(WBNode(name: "Row_\(i)", cls: "Overlay", props: [:],
                                                       slot: ["t": "VerticalBoxSlot", "Padding": ["Top": 8.0, "Bottom": 8.0]]))
                if let bn = WBStore.shared.component("WB_ChoiseSimpleButton") {
                    bn.name = "Opt_\(i)"
                    bn.slot = ["t": "OverlaySlot"]
                    let b = row.addDynamicChild(bn)
                    tree.setText(b, "NavText", label)
                    btn = b
                }
                if let hn = WBStore.shared.component("WB_Guide_Button") {
                    hn.name = "Help_\(i)"
                    hn.props["HelpKind"] = 7
                    var rt = asDict(hn.props["RenderTransform"]) ?? [:]
                    rt["Scale"] = [0.8, 0.8]
                    hn.props["RenderTransform"] = rt
                    hn.slot = ["t": "OverlaySlot", "Padding": ["Right": -120.0],
                               "HorizontalAlignment": 3, "VerticalAlignment": 2]
                    let hv = row.addDynamicChild(hn)
                    if let hb = tree.button(in: hv, named: "OpenButton") {
                        hb.onPress = { [weak self] in self?.guidePressed(kind: 7) }
                        guideButtons.append(hb)
                    }
                }
            } else if let bn = WBStore.shared.component("WB_ChoiseSimpleButton") {
                bn.name = "ChoiceButton_\(i)"
                bn.slot = ["t": "VerticalBoxSlot", "Padding": ["Top": 8.0, "Bottom": 8.0]]
                let b = panel.addDynamicChild(bn)
                tree.setText(b, "NavText", label)
                btn = b
            }
            guard let b = btn, let nb = tree.button(in: b, named: "NavButton") else { continue }
            // WBTreeView.endTouch plays soundClick (default ClickButton); focus() plays soundFocus.
            nb.soundClick = clickSound
            nb.soundFocus = focusSound
            nb.onPress = { [weak self] in
                guard let self = self, !self.closed else { return }
                self.pick(i)
            }
            buttons.append(nb)
            if firstNav == nil { firstNav = nb }
        }
        tree.relayout()
        // UDGTitle: if (!I) C->Focus(X, true); DGScript Ask: if (!I) C->Focus(X, true).
        if let f = firstNav { tree.focus(f, quiet: true) }
        dgLog("G06 ChoiseSimple open options=\(options.count) help=\(help) rows=\(buttons.count) focus=0\n")
    }

    /// UDGHelp::Ready/DGHelpButton press for the option guide. For Kind 7 (HELP_050) the tutorial
    /// shows Help/HELP_050_TITLE + HELP_050_TEXT.
    func guidePressed(kind: Int) {
        guard !closed, let h = host else { return }
        let k = g06HelpKey(kind)
        tutorial = g06ShowTutorial(host: h, table: "Help", titleKey: k + "_TITLE", bodyKey: k + "_TEXT")
        dgLog("G06 ChoiseSimple guide kind=\(kind) page=\(k) opened=\(tutorial != nil ? 1 : 0)\n")
    }

    private func pick(_ index: Int) {
        let cb = onPick
        close()
        cb?(index)
    }

    /// UDGUI::Close(C) after the press callback picked the option (or the caller dropped the dialog).
    func close() {
        guard !closed else { return }
        closed = true
        tree.tickPaused = true
        tree.removeFromSuperview()
        onPick = nil
        dgLog("G06 ChoiseSimple closed\n")
    }

    func button(at index: Int) -> WBNodeView? {
        index >= 0 && index < buttons.count ? buttons[index] : nil
    }

    var isOpen: Bool { !closed }
    var view: WBTreeView { tree }
}
