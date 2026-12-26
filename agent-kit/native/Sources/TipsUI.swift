import UIKit

// MARK: - G06: notes list (UDGTips, DGMenus.cpp 617-660)
//
// WB_TipsList: 18 entries per page in the 3-column EntryGrid (WB_TipsList_Entry components),
// PreviousPageButton / NextPageButton / PageText only when there is more than one page, entry
// labels from DA_Tips.json (TextKey; table "UI" for SYS_DIALOGUE*, else "Item"). Locked entries show
// the full-width question marks and only play Error; unlocked ones play Memo_Open, enter ReadTips
// and open the shared UDGTutorial (WB_TutorialDialog) with <Key>_TITLE / <Key>_TEXT.

/// GDGData::LoadJson("Game/Gameplay/MainGame/Tips/DA_Tips.json") -> Entries[].TextKey
func g06TipKeys() -> [String] {
    guard let d = Res.shared.dataJSON("data/Game/Gameplay/MainGame/Tips/DA_Tips.json") as? JObj,
          let arr = d["Entries"] as? [Any] else { return [] }
    var out: [String] = []
    for v in arr {
        guard let o = v as? JObj, let k = o["TextKey"] as? String, !k.isEmpty else { continue }
        out.append(k)
    }
    return out
}

/// TipTable: SYS_DIALOGUE* lives in UI, everything else in Item.
func g06TipTable(_ key: String) -> String {
    key.hasPrefix("SYS_DIALOGUE") ? "UI" : "Item"
}

func g06TipPages() -> Int {
    max(1, (g06TipKeys().count + 17) / 18)
}

/// UDGProgress::Tips.Contains(Key) || (SYS_DIALOGUE_FEMMEART_* && Tips contains "PaintingMemo" + last 2).
func g06TipHas(_ key: String) -> Bool {
    if dgProgress.tips.contains(key) { return true }
    if key.hasPrefix("SYS_DIALOGUE_FEMMEART_") {
        let suffix = String(key.suffix(2))
        if dgProgress.tips.contains("PaintingMemo" + suffix) { return true }
    }
    return false
}

// MARK: - Shared UDGTutorial dialog (WB_TutorialDialog, UDGTutorial DGMenus.cpp 212-224)

/// UDGUI::Tutorial(Title, Body, Done): opens WB_TutorialDialog at priority 130. The holder keeps the
/// controller alive until its fade-out finishes (the tree itself only owns the view).
final class G06TutorialController {
    private static var active: [G06TutorialController] = []
    let tree: WBTreeView
    weak var host: UIView?
    private var out: CGFloat = -1
    private var gone = false
    var onDone: (() -> Void)?

    init?(host: UIView, title: String, body: String, onDone: (() -> Void)? = nil) {
        guard let def = WBStore.shared.screen("WB_TutorialDialog") else { return nil }
        self.host = host
        self.tree = WBTreeView(screen: def)
        self.onDone = onDone
        tree.frame = host.bounds
        tree.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(tree)
        G06TutorialController.active.append(self)

        // UDGTutorial::Ready: SE OpenInfoPanel; Play(FadeIn) if it has one; RenderOpacity 0.
        AudioEngine.shared.playSE("OpenInfoPanel", ui: true)
        if tree.animDef("FadeIn", scope: nil) != nil { tree.play("FadeIn") }
        tree.setOpacity(tree.rootView, 0)
        tree.setText("Text_Title", title)
        tree.setText("Text_Body", body)
        tree.onClick("OkButton") { [weak self] in self?.back() }
        tree.onBackSwipe = { [weak self] in self?.back() }
        tree.tickHandlers.append { [weak self] dt in self?.tick(dt) }
        dgLog("G06 Tutorial open title=\(title.prefix(40)) fadesIn=\(tree.animDef("FadeIn", scope: nil) != nil ? 1 : 0)\n")
    }

    /// UDGTutorial::OnBack: no answer before .2 s; fade out .2 s then Done.
    func back() {
        guard !gone, out < 0, tree.age >= 0.2 else { return }
        out = 0
    }

    private func tick(_ dt: CGFloat) {
        if out < 0 {
            tree.setOpacity(tree.rootView, min(CGFloat(tree.age) / 0.2, 1))
            return
        }
        out += min(max(dt, 0), 0.1)
        tree.setOpacity(tree.rootView, max(0, 1 - out / 0.2))
        if out >= 0.2 && !gone {
            gone = true
            tree.tickPaused = true
            tree.removeFromSuperview()
            let cb = onDone
            onDone = nil
            G06TutorialController.active.removeAll { $0 === self }
            dgLog("G06 Tutorial closed\n")
            cb?()
        }
    }

    /// Host teardown / screen change: remove immediately without the Done callback.
    func closeNow() {
        guard !gone else { return }
        gone = true
        tree.tickPaused = true
        tree.removeFromSuperview()
        onDone = nil
        G06TutorialController.active.removeAll { $0 === self }
    }

    var isOpen: Bool { !gone }
    var view: WBTreeView { tree }
}

@discardableResult
func g06ShowTutorial(host: UIView, title: String, body: String, onDone: (() -> Void)? = nil) -> G06TutorialController? {
    G06TutorialController(host: host, title: title, body: body, onDone: onDone)
}

/// UDGUI::Tutorial(table, titleKey, bodyKey) convenience.
@discardableResult
func g06ShowTutorial(host: UIView, table: String, titleKey: String, bodyKey: String, onDone: (() -> Void)? = nil) -> G06TutorialController? {
    g06ShowTutorial(host: host, title: g06T(table, titleKey), body: g06T(table, bodyKey), onDone: onDone)
}

// MARK: - G06TipsController

final class G06TipsController {
    let tree: WBTreeView
    weak var host: UIView?
    var onClose: (() -> Void)?

    private(set) var page = 0
    private(set) var pages = 1
    private(set) var keys: [String] = []
    private(set) var closed = false
    private var entries: [Entry] = []
    private var grid: WBNodeView?

    private final class Entry {
        let key: String
        let has: Bool
        let view: WBNodeView
        let button: WBNodeView?
        init(key: String, has: Bool, view: WBNodeView, button: WBNodeView?) {
            self.key = key; self.has = has; self.view = view; self.button = button
        }
    }

    init?(host: UIView, onClose: (() -> Void)? = nil) {
        guard let def = WBStore.shared.screen("WB_TipsList") else { return nil }
        self.host = host
        self.tree = WBTreeView(screen: def)
        self.onClose = onClose
        tree.frame = host.bounds
        tree.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(tree)
        ready()
    }

    /// UDGTips::Ready + Fill (DGMenus.cpp 625-652).
    private func ready() {
        keys = g06TipKeys()
        pages = max(1, (keys.count + 17) / 18)
        page = 0
        grid = tree.find("EntryGrid")
        // WB_TipsList defaults: ColumnCount 3, EntriesPerPage 18 (the grid node itself carries no ColumnCount).
        grid?.node.props["_cols"] = 3
        tree.onClick("BackButton") { [weak self] in self?.onBack() }
        tree.onClick("PreviousPageButton") { [weak self] in self?.turn(-1) }
        tree.onClick("NextPageButton") { [weak self] in self?.turn(1) }
        let multi = pages > 1
        tree.show("PreviousPageButton", multi)
        tree.show("NextPageButton", multi)
        tree.show("PageText", multi)
        tree.onBackSwipe = { [weak self] in self?.onBack() }
        fill()
        if let first = firstFocus() { tree.focus(first, quiet: true) }
        dgLog("G06 Tips ready keys=\(keys.count) pages=\(pages) entries=\(entries.count)\n")
    }

    /// UDGTips::Fill: clears the grid, rebuilds the 18 cells of the current page, updates page text.
    private func fill() {
        guard let g = grid else { return }
        tree.focus(nil, quiet: true)
        for c in g.children { tree.removeScope(c) }
        entries.removeAll()
        tree.setText("PageText", "\(page + 1) / \(pages)")
        let lo = page * 18
        let hi = min(keys.count, (page + 1) * 18)
        var i = lo
        while i < hi {
            defer { i += 1 }
            let key = keys[i]
            guard let node = WBStore.shared.component("WB_TipsList_Entry") else { continue }
            node.name = "Entry_\(i)"
            node.slot = ["t": "UniformGridSlot", "Row": (i % 18) / 3, "Column": i % 3]
            let v = g.addDynamicChild(node)
            let has = g06TipHas(key)
            if has {
                tree.setText(v, "EntryText", g06T(g06TipTable(key), key + "_TITLE"))
            } else {
                tree.setText(v, "EntryText", "？？？？？")
            }
            tree.setVis(v, "NewBadge", (has && !dgProgress.readTips.contains(key)) ? 4 : 1)
            let btn = tree.button(in: v, named: "NavButton")
            btn?.onPress = { [weak self] in self?.entryPressed(key, has: has, view: v) }
            entries.append(Entry(key: key, has: has, view: v, button: btn))
        }
        tree.relayout()
    }

    /// Entry press (DGMenus.cpp 646-651).
    private func entryPressed(_ key: String, has: Bool, view: WBNodeView) {
        if !has {
            AudioEngine.shared.playSE("Error", ui: true)
            return
        }
        AudioEngine.shared.playSE("Memo_Open", ui: true)
        if !dgProgress.readTips.contains(key) {
            dgProgress.readTips.append(key)
            // The original marks it read at once and persists on the next U->Save(); persist here too
            // so a read note stays read across launches even if no SaveRun happens.
            progress_save()
        }
        tree.setVis(view, "NewBadge", 1)
        let table = g06TipTable(key)
        g06ShowTutorial(host: host ?? superviewHost(), title: g06T(table, key + "_TITLE"), body: g06T(table, key + "_TEXT"))
    }

    private func superviewHost() -> UIView {
        tree.superview ?? tree
    }

    /// UDGTips::OnKey(Q/E or shoulders): page step, SwitchTab sound; nil when there is only one page.
    func keyPage(_ delta: Int) -> Bool {
        guard delta != 0, pages >= 2 else { return false }
        page = ((page + delta) % pages + pages) % pages
        AudioEngine.shared.playSE("SwitchTab", ui: true)
        fill()
        if let first = firstFocus() { tree.focus(first, quiet: true) }
        return true
    }

    private func turn(_ delta: Int) {
        page = ((page + delta) % pages + pages) % pages
        fill()
        if let first = firstFocus() { tree.focus(first, quiet: true) }
        dgLog("G06 Tips page=\(page + 1)/\(pages)\n")
    }

    /// UDGTips::FirstFocus: first WB_TipsList_Entry button on the page.
    func firstFocus() -> WBNodeView? {
        for e in entries { if let b = e.button { return b } }
        return nil
    }

    /// UDGTips::OnBack (also the remote back): CancelSelected, close.
    func onBack() {
        guard !closed else { return }
        AudioEngine.shared.playSE("CancelSelected", ui: true)
        close()
    }

    func handleBack() { onBack() }

    func close() {
        guard !closed else { return }
        closed = true
        tree.tickPaused = true
        tree.removeFromSuperview()
        let cb = onClose
        onClose = nil
        dgLog("G06 Tips closed page=\(page + 1)/\(pages)\n")
        cb?()
    }
}
