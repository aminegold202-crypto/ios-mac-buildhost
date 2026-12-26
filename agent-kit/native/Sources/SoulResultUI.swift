import UIKit

// MARK: - G06: soul helpers + soul result screen (UDGSoulScreen / WB_SoulResult)
//
// DGSearch.cpp 96-117: Ghost(S, bMenu) resolves the flipbook from
// data/Game/Gameplay/MainGame/Soul/DA_Soul_<Kind>_<Name>.json (MenuIconFlipbook / IconFlipbook,
// PF_GHOST_A_Menu / PF_GHOST_A fallback); SoulList() is the last (up to 5) souls from G.recent with
// their SoulsSkill name / text. DGMenus.cpp 486-531: UDGSoulScreen stats, owned/recent soul buttons
// (WB_GameMenu_SoulButton) laid into SoulPanel, focus popup (SoulPopup) and the 10 fps ghost frames.

func g06SoulID(_ s: Int) -> String {
    guard s >= 0, s < soul_ids.count else { return "" }
    return soul_ids[s]
}

func g06SoulName(_ s: Int) -> String {
    let id = g06SoulID(s)
    return id.isEmpty ? "" : g06Souls(id + "_NAME")
}

func g06SoulText(_ s: Int) -> String {
    let id = g06SoulID(s)
    return id.isEmpty ? "" : g06Souls(id + "_TEXT")
}

/// DGSearch.cpp 96-102 Ghost(S, bMenu).
func g06SoulGhostName(_ s: Int, menu: Bool) -> String {
    let fallback = menu ? "PF_GHOST_A_Menu" : "PF_GHOST_A"
    let id0 = g06SoulID(s)
    guard !id0.isEmpty else { return fallback }
    var id = id0
    if id.hasPrefix("SOULS_") { id.removeFirst("SOULS_".count) }
    let parts = id.split(separator: "_", maxSplits: 1, omittingEmptySubsequences: false)
    guard parts.count == 2 else { return fallback }
    var a = String(parts[0]), b = String(parts[1])
    let caps = ["Blessed", "Drunkard", "Envy", "Gluttony", "Greed", "Lust", "Miser", "Pride",
                "Rejection", "Sloth", "Wrath", "Charity", "Courage", "Dareka", "Faith", "Hope",
                "Ice", "Justice", "Order", "Prudence", "Gold", "Silver"]
    for c in caps where b.uppercased().hasPrefix(c.uppercased()) {
        b = c + String(b.dropFirst(c.count))
        break
    }
    if let f = a.first { a = String(f) + String(a.dropFirst()).lowercased() }
    let rel = "data/Game/Gameplay/MainGame/Soul/DA_Soul_\(a)_\(b).json"
    if let j = Res.shared.dataJSON(rel) as? JObj,
       let v = j[menu ? "MenuIconFlipbook" : "IconFlipbook"] as? String, !v.isEmpty {
        return v
    }
    return fallback
}

/// ADGSprite::Seq(name): data/Seq.json flipbook [(asset path, end time)] resolved through Res.
enum G06SeqAssets {
    private static var cache: [String: [(img: UIImage, asset: String)]] = [:]

    static func frames(_ name: String) -> [(img: UIImage, asset: String)] {
        let key = name.replacingOccurrences(of: "-", with: "_")
        if let c = cache[key] { return c }
        var out: [(img: UIImage, asset: String)] = []
        if let root = Res.shared.dataJSON("data/Seq.json") as? JObj, let arr = root[key] as? [Any] {
            for v in arr {
                guard let a = v as? [Any], let p = a.first as? String else { continue }
                if let im = Res.shared.image(asset: p) { out.append((img: im, asset: p)) }
            }
        }
        cache[key] = out
        return out
    }
}

struct G06SoulShown {
    let soul: Int
    let name: String
    let text: String
    let flipbook: String
    let frames: [(img: UIImage, asset: String)]
}

/// DGSearch.cpp 107-117 UDGDirector::SoulList: last min(G.recent_n, 5) souls of G.recent.
func g06SoulShownList() -> [G06SoulShown] {
    var out: [G06SoulShown] = []
    let n = min(max(G.recent_n, 0), 5)
    for k in 0..<n {
        let s = G.recent[k]
        guard s >= 0, s < souls.count else { continue }
        let fb = g06SoulGhostName(s, menu: true)
        out.append(G06SoulShown(soul: s, name: g06SoulName(s), text: g06SoulText(s), flipbook: fb,
                                frames: G06SeqAssets.frames(fb)))
    }
    return out
}

/// UDGDirector::SoulBonus (DGSearch.cpp 106): what the souls add to the limit (own bonus + the
/// soul being drunk this run, round_max in a match or nr_max waiting for the next round) and to the hand.
func g06SoulBonusTotals() -> (limit: Int, hand: Int) {
    let b = soul_bonus()
    let extra = G.where_ == 0 ? G.round_max : G.nr_max
    return (b.mx + extra, b.hd)
}

// MARK: - G06SoulResultController (WB_SoulResult)

final class G06SoulResultController {
    let tree: WBTreeView
    weak var host: UIView?
    var onOk: (() -> Void)?
    var onClose: (() -> Void)?
    private(set) var closed = false
    private(set) var soulsShown: [G06SoulShown] = []

    private struct GhostEntry {
        let button: WBNodeView?
        let icon: WBNodeView?
        let frameIdx: Int
        let frames: [(img: UIImage, asset: String)]
    }
    private var ghostEntries: [GhostEntry] = []
    private var tickInstalled = false

    init?(host: UIView, onOk: (() -> Void)? = nil) {
        guard let def = WBStore.shared.screen("WB_SoulResult") else { return nil }
        self.host = host
        self.onOk = onOk
        self.tree = WBTreeView(screen: def)
        tree.frame = host.bounds
        tree.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(tree)
        ready()
    }

    /// UDGSoulScreen::Ready (DGMenus.cpp 486-500).
    private func ready() {
        // the whole value, and in brackets how much of it the souls add
        let bonus = g06SoulBonusTotals()
        func stat(_ prefix: String, _ v: Int, _ e: Int) {
            tree.setText(prefix + "ValueText", "\(max(0, v))")
            tree.setText(prefix + "BonusText", "(+\(e))")
            tree.show(prefix + "BonusText", e > 0, 4)
        }
        stat("AlcoholMax", level_max_alc() + bonus.limit, bonus.limit)
        stat("LP", G.lives, 0)
        stat("InitialHand", min(5, start_hand()), 0)
        stat("HandLimit", hand_limit_calc(), bonus.hand)
        tree.show("SoulPopup", false)

        soulsShown = g06SoulShownList()
        if let panel = tree.find("SoulPanel") {
            for (i, sh) in soulsShown.enumerated() {
                guard let node = WBStore.shared.component("WB_GameMenu_SoulButton") else { continue }
                node.name = "G06Soul_\(i)"
                node.slot = ["t": "HorizontalBoxSlot"]
                let v = panel.addDynamicChild(node)
                let btn = tree.button(in: v, named: "NavButton")
                // B->OnPress = [] {}; B->SoundFocus = FocusButton
                btn?.onPress = {}
                if let b = btn { b.soundFocus = "FocusButton" }
                let icon = tree.find(v, "SoulIcon")
                ghostEntries.append(GhostEntry(button: btn, icon: icon, frameIdx: -1, frames: sh.frames))
            }
        }
        tree.onClick("OkButton") { [weak self] in self?.okPressed() }
        tree.onBackSwipe = { [weak self] in self?.okPressed() }
        tree.onFocusChange = { [weak self] b in self?.focusChanged(b) }
        if !tickInstalled {
            tickInstalled = true
            tree.tickHandlers.append { [weak self] dt in self?.tick(dt) }
        }
        tree.relayout()
        if let ok = tree.button(named: "OkButton") { tree.focus(ok, quiet: true) }
        tick(0)
        dgLog("G06 SoulResult ready souls=\(soulsShown.count) ghosts=\(ghostEntries.count) alcohol=\(level_max_alc() + bonus.limit) limitBonus=\(bonus.limit) handBonus=\(bonus.hand) recent_n=\(G.recent_n)\n")
    }

    /// B->OnFocusGained / OnFocusLost: popup shows the focused soul's name and text.
    private func focusChanged(_ b: WBNodeView?) {
        guard !closed else { return }
        var focusedSoul = -1
        if let b = b {
            for (i, e) in ghostEntries.enumerated() where e.button === b {
                focusedSoul = i
                break
            }
        }
        if focusedSoul >= 0, focusedSoul < soulsShown.count {
            let sh = soulsShown[focusedSoul]
            tree.setText("SoulPopupNameText", sh.name)
            tree.setText("SoulPopupDescriptionText", sh.text)
            tree.show("SoulPopup", true, 4)
            dgLog("G06 SoulResult focus soul=\(sh.soul) name=\(sh.name)\n")
        } else {
            tree.show("SoulPopup", false)
        }
    }

    /// UDGSoulScreen::Tick1: every soul icon advances through its menu flipbook at 10 fps.
    private func tick(_ dt: CGFloat) {
        guard !closed, !ghostEntries.isEmpty else { return }
        let age = tree.age
        for i in ghostEntries.indices {
            let e = ghostEntries[i]
            guard let icon = e.icon, !e.frames.isEmpty else { continue }
            let idx = Int(age * 10) % e.frames.count
            if idx == e.frameIdx { continue }
            ghostEntries[i] = GhostEntry(button: e.button, icon: icon, frameIdx: idx, frames: e.frames)
            let f = e.frames[idx]
            var brush = asDict(icon.node.props["Brush"]) ?? [:]
            if (brush["ResourceObject"] as? String) != f.asset {
                brush["ResourceObject"] = f.asset
                brush["ImageSize"] = [Double(f.img.size.width), Double(f.img.size.height)]
                icon.node.props["Brush"] = brush
                icon.setNeedsDisplay()
            }
        }
    }

    private func okPressed() {
        guard !closed else { return }
        let cb = onOk
        close()
        cb?()
    }

    /// Hardware/remote back (WB_SoulResult has only OkButton in the original; back confirms).
    func handleBack() { okPressed() }

    func close() {
        guard !closed else { return }
        closed = true
        tree.tickPaused = true
        tree.removeFromSuperview()
        let cb = onClose
        onClose = nil
        dgLog("G06 SoulResult closed\n")
        cb?()
    }
}
