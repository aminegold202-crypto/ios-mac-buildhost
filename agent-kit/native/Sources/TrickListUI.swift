import UIKit

// MARK: - G06: Drunken Deception list (UDGTrickList, DGMenus.cpp 479-615)
//
// WB_TrickList (opened from WB_GameMenu TrickListButton, priority 60) and WB_SoulTrickResult
// (opened by UDGDirector::SoulResult, priority 46) share this controller: 10 card buttons
// (1-3 TopRow, 4-10 BottomRow), focus-grow spring (BCS_TrickCardFocusScaleSettings), 4-rank
// popup on the right, description image on the left, SeenRanks[I]/SeenRanks[100] bookkeeping.

final class G06TrickListController {
    let tree: WBTreeView
    let isResult: Bool
    var onClose: (() -> Void)?
    var onOk: (() -> Void)?

    /// FirstFocus card index (1-based); 1 by default, lowest unseen card in WB_TrickList.
    private(set) var first = 1
    private(set) var openCard = 0
    private(set) var closed = false

    private struct Grow { var from: CGFloat = 1; var to: CGFloat = 1; var now: CGFloat = 1; var t: CGFloat = 0 }
    private var grow: [Int: Grow] = [:]
    private var cardRoot: [Int: WBNodeView] = [:]
    private var cardBody: [Int: WBNodeView] = [:]
    private var cardButtons: [Int: WBNodeView] = [:]
    private var panels: [WBNodeView] = []

    init?(screenName: String, onClose: (() -> Void)? = nil) {
        guard let def = WBStore.shared.screen(screenName) else { return nil }
        self.tree = WBTreeView(screen: def)
        self.isResult = (screenName == "WB_SoulTrickResult")
        self.onClose = onClose
        ready()
    }

    // MARK: Ready (DGMenus.cpp 553-572)

    private func ready() {
        if !isResult {
            // Opening the list records how much there was; the badge beside Drunken Deception clears.
            dgProgress.seenRanks[100] = g06KnownAll()
            progress_save()
        }
        guard let topRow = tree.find("TopRow"), let bottomRow = tree.find("BottomRow") else { return }
        for i in 1...10 {
            let row = i <= 3 ? topRow : bottomRow
            guard let node = WBStore.shared.component("WB_TrickList_Card") else { continue }
            node.name = "Card_\(i)"
            node.slot = ["t": "HorizontalBoxSlot"]
            let c = row.addDynamicChild(node)
            cardRoot[i] = c
            let best = g06Known(i)
            let bKnown = best >= 0
            let icon = bKnown ? "/Game/Bacchus/Art/Prop/Card/" + GameData.shared.cardIcon(type: i - 1, rank: best)
                              : "/Game/Bacchus/Art/Prop/Card/T_CARD_I_99_Background"
            tree.setImage(c, "CardImage", icon)
            // Show(NewBadge, cond, HitTestInvisible): drawn, not hit-testable. In the port's visibility
            // encoding 1 = collapsed, 2 = hidden, 3 = visible+interactive, 4 = visible non-interactive.
            tree.setVis(c, "NewBadge", g06Seen(i) < best + 1 ? 4 : 1)
            if let b = tree.button(in: c, named: "NavButton") {
                b.onPress = { [weak self] in self?.cardPressed(i) }
                cardButtons[i] = b
            }
            if let body = tree.find(c, "Overlay_Root") {
                body.node.props["RenderTransformPivot"] = [0.5, 0.5]
                body.applyVisual()
                cardBody[i] = body
            }
            grow[i - 1] = Grow()
        }
        if !isResult {
            // The first new one (lowest index with Seen(I) < Known(I) + 1; descending loop).
            for i in stride(from: 10, through: 1, by: -1) where g06Seen(i) < g06Known(i) + 1 { first = i }
        }
        tree.show("RankDialogDim", false)
        tree.show("RankPopupOnRight", false)
        tree.onClick("BackButton") { [weak self] in self?.onBack() }
        if isResult {
            // if (bResult) { SetRenderOpacity(0); Bars(); }
            tree.setOpacity(tree.rootView, 0)
            bars()
        }
        tree.onClick("OkButton") { [weak self] in self?.okPressed() }
        tree.onFocusChange = { [weak self] b in self?.focusChanged(b) }
        tree.tickHandlers.append { [weak self] dt in self?.tick(dt) }
        tree.relayout()
        dgLog("G06 TrickList ready screen=\(tree.screenName) result=\(isResult ? 1 : 0) first=\(first) knownAll=\(g06KnownAll()) seen100=\(dgProgress.seenRanks[100] ?? 0)\n")
    }

    // MARK: focus / grow spring (DGMenus.cpp 567, 573-582)

    private func focusChanged(_ b: WBNodeView?) {
        for (i, btn) in cardButtons {
            let focused = (btn === b)
            let want: CGFloat = focused ? 1.1 : 1
            guard grow[i - 1]?.to != want else { continue }
            let prevNow = grow[i - 1]?.now ?? 1
            grow[i - 1]?.from = prevNow
            grow[i - 1]?.to = want
            grow[i - 1]?.t = 0
        }
    }

    private func tick(_ dt: CGFloat) {
        if isResult { tree.setOpacity(tree.rootView, min(1, CGFloat(tree.age) / 0.2)) }
        for (i, g0) in grow where g0.now != g0.to {
            var g = g0
            let bUp = g.to > g.from
            g.t += min(max(dt, 0), 1 / 30)
            let a = min(1, g.t / (bUp ? 0.14 : 0.09))
            let u = a - 1
            g.now = a >= 1 ? g.to : g.from + (g.to - g.from) * (bUp ? 1 + u * u * (2.70158 * u + 1.70158) : 1 - u * u)
            grow[i] = g
            tree.applyTransform(cardBody[i], scale: CGPoint(x: g.now, y: g.now))
        }
    }

    // MARK: card press / ranks (DGMenus.cpp 565, 584-614)

    private func cardPressed(_ i: Int) {
        guard openCard == 0 else { return }
        if g06Known(i) >= 0 {
            ranks(i)
        } else {
            AudioEngine.shared.playSE("Error", ui: true)
        }
    }

    private func ranks(_ i: Int) {
        openCard = i
        guard let box = tree.find("RankPopupOnRight") else { return }
        for p in panels { p.removeDynamicFromTree() }
        panels.removeAll()
        AudioEngine.shared.playSE("OpenInfoPanel", ui: true)
        let cardJSON = Res.shared.dataJSON(String(format: "data/Game/Gameplay/MainGame/SkillItem/DA_SkillItemV2_%04d.json", i)) as? JObj
        let req = (cardJSON?["RankRequiredAlcohol"] as? [Any])?.map { intv($0, 0) } ?? []
        let best = g06Known(i)
        let q = g06UI("SYS_05BTN_MNU_050")
        for r in 0..<4 {
            guard let node = WBStore.shared.component("WB_TrickList_RankPanel") else { continue }
            node.slot = ["t": "VerticalBoxSlot"]
            let p = box.addDynamicChild(node)
            let bKnown = r <= best
            let name = bKnown ? g06Trick(String(format: "SYS_00TRK_%02d_00", i)) + " " + g06Trick(String(format: "SYS_00TRK_00_%02d", r + 1)) : q
            let desc = bKnown ? g06Trick(String(format: "SYS_00TRK_%02d_%02d", i, r + 1)) : q
            let need = (bKnown && r < req.count) ? "\(card_need(i - 1, r))" : q
            tree.setText(p, "NameText", name)
            tree.setText(p, "DescriptionText", desc)
            tree.setText(p, "RequiredAlcoholText", g06Fmt(g06UI("SYS_05BTN_MNU_051"), [need]))
            tree.setVis(p, "NewBadge", (bKnown && g06Seen(i) < r + 1) ? 4 : 1)
            panels.append(p)
        }
        // seen once is enough: gone from the card and the menu, and it stays that way.
        dgProgress.seenRanks[i] = best + 1
        dgProgress.seenRanks[100] = g06KnownAll()
        progress_save()
        if let c = cardRoot[i] { tree.setVis(c, "NewBadge", 1) }
        tree.show("RankDialogDim", true)
        tree.show("RankPopupOnRight", true)
        // BCS_TrickImageLibrary::ApplyTrickDescriptionImage: fits 720 x 720 times the card's own scale.
        var picFound = false
        if let pic = tree.find("TrickImageOnRight") {
            var tex = ""
            var scale: CGFloat = 1
            if let d = cardJSON {
                tex = strv(d["DescriptionImage"]) ?? ""
                if let n = d["DescriptionImageScale"] as? NSNumber { scale = CGFloat(n.doubleValue) }
            }
            let prefix = tex.hasPrefix("T_BOTTLE") ? "/Game/Bacchus/Art/Prop/Drink/Texture/" : "/Game/Bacchus/Art/Prop/Glass/Texture/T_GLASS_A_TYPEA_SELECT/"
            if best >= 0 && !tex.isEmpty, let img = Res.shared.image(asset: prefix + tex) {
                let full = img.size
                let fit = min(720 / max(1, full.width), 720 / max(1, full.height)) * scale
                var brush = asDict(pic.node.props["Brush"]) ?? [:]
                brush["ResourceObject"] = prefix + tex
                brush["ImageSize"] = [Double(full.width * fit), Double(full.height * fit)]
                pic.node.props["Brush"] = brush
                pic.setNeedsDisplay()
                picFound = true
            }
        }
        tree.show("TrickImageOnRight", picFound, 4)
        setCardsEnabled(false)
        bars()
        tree.focus(nil, quiet: true)
        tree.relayout()
        dgLog("G06 TrickList ranks card=\(i) best=\(best) seen=\(g06Seen(i)) panels=\(panels.count) descImage=\(picFound ? 1 : 0)\n")
    }

    private func closeRanks() {
        openCard = 0
        bars()
        tree.show("RankDialogDim", false)
        tree.show("RankPopupOnRight", false)
        tree.show("TrickImageOnRight", false)
        setCardsEnabled(true)
        let target = cardButtons[first] ?? cardButtons[1]
        if let t = target { tree.focus(t, quiet: true) }
    }

    private func setCardsEnabled(_ en: Bool) {
        for i in 1...10 { tree.setEnabled(cardButtons[i], en) }
    }

    /// After a soul: OK, and Back only while a card is open (DGMenus.cpp 584).
    private func bars() {
        guard isResult else { return }
        tree.show("OkButton", openCard == 0)
        tree.show("BackButton", openCard != 0)
        tree.show("BackGuideGlyph", openCard != 0, 4)
    }

    private func okPressed() {
        guard openCard == 0, !closed else { return }
        let cb = onOk
        close()
        cb?()
    }

    private func onBack() {
        if isResult && openCard == 0 { return }
        AudioEngine.shared.playSE("CancelSelected", ui: true)
        if openCard != 0 { closeRanks() } else { close() }
    }

    /// UDGButton::OnBack (hardware/remote back / BackButton).
    func handleBack() { onBack() }

    /// FirstFocus (DGMenus.cpp 613): nil while a rank popup is open.
    func firstFocus() -> WBNodeView? {
        if openCard != 0 { return nil }
        return cardButtons[first] ?? cardButtons[1]
    }

    func focusFirst() {
        if let b = firstFocus() { tree.focus(b, quiet: true) }
    }

    func close() {
        guard !closed else { return }
        closed = true
        tree.tickPaused = true
        tree.removeFromSuperview()
        let cb = onClose
        onClose = nil
        cb?()
    }
}
