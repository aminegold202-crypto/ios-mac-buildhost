import UIKit

// MARK: - G06: WB_ItemGet (ShowItemGet / WaitPickKeyItems info-only key card)
//
// DGScript.cpp 936-942 (ShowItemGet): UDGUI::Open("WB_ItemGet", 64); Image_Item brush from the
// arg2 texture; Dialogue_Frame: Text_Heading = Title, Text_Sub = Text, SoulTrickHelpButton hidden;
// OkButton closes; focus OkButton.
// DGScript.cpp 987-992 (WaitPickKeyItems hover card): "WB_ItemGet" priority 16, HitTestInvisible,
// Backdrop/OkButton/ScaleBox_0 hidden, Item/SYS_00KEY_0x_00/_01 text, SoulTrickHelpButton hidden,
// SizeBox_DialogueFrame anchored to the bottom (Y=1) 40 px above the edge, RenderOpacity 0 and
// SoftShow .2 s (FadeInSeconds .2). WaitPickKeyItems pick (995-996): G.keys |= Bit,
// G.keys_ever |= Bit, fragment unlocks Astaquila, SE RewardKey.

final class G06ItemGetController {
    let tree: WBTreeView
    weak var host: UIView?
    let infoOnly: Bool
    var onClose: (() -> Void)?
    private(set) var closed = false
    private var age: CGFloat = 0
    private let fadeSeconds: CGFloat = 0.2
    private static var active: [G06ItemGetController] = []

    /// ShowItemGet (DGScript.cpp 936-942), priority 64.
    init?(host: UIView, title: String, text: String, imageAsset: String = "", onClose: (() -> Void)? = nil) {
        guard let def = WBStore.shared.screen("WB_ItemGet") else { return nil }
        self.host = host
        self.infoOnly = false
        self.onClose = onClose
        self.tree = WBTreeView(screen: def)
        tree.frame = host.bounds
        tree.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(tree)
        if !imageAsset.isEmpty { tree.setImage("Image_Item", imageAsset) }
        if let f = tree.find("Dialogue_Frame") {
            tree.setText(f, "Text_Heading", title)
            tree.setText(f, "Text_Sub", text)
            tree.setVis(f, "SoulTrickHelpButton", 1)
        }
        tree.onClick("OkButton") { [weak self] in self?.close() }
        if let ok = tree.button(named: "OkButton") { tree.focus(ok, quiet: true) }
        G06ItemGetController.active.append(self)
        dgLog("G06 ItemGet open title=\(title.prefix(40)) image=\(imageAsset.isEmpty ? "-" : imageAsset) focus=OkButton\n")
    }

    /// WaitPickKeyItems hover card (DGScript.cpp 987-992), priority 16, HitTestInvisible.
    init?(host: UIView, infoOnly: Bool, title: String, text: String) {
        guard infoOnly, let def = WBStore.shared.screen("WB_ItemGet") else { return nil }
        self.host = host
        self.infoOnly = true
        self.tree = WBTreeView(screen: def)
        tree.frame = host.bounds
        tree.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        // ESlateVisibility::HitTestInvisible: never takes touches.
        tree.isUserInteractionEnabled = false
        host.addSubview(tree)
        tree.show("Backdrop", false)
        tree.show("OkButton", false)
        tree.show("ScaleBox_0", false)
        if let f = tree.find("Dialogue_Frame") {
            tree.setText(f, "Text_Heading", title)
            tree.setText(f, "Text_Sub", text)
            tree.setVis(f, "SoulTrickHelpButton", 1)
            // FAnchors Y = 1 and SetPosition(Y = -40) on SizeBox_DialogueFrame (InfoOnlyBottomMargin 40).
            if let sb = tree.find(f, "SizeBox_DialogueFrame") {
                if var sl = sb.node.slot, var ld = asDict(sl["LayoutData"]) {
                    var anchors = asDict(ld["Anchors"]) ?? [:]
                    anchors["Minimum"] = [0.5, 1.0]
                    anchors["Maximum"] = [0.5, 1.0]
                    ld["Anchors"] = anchors
                    var off = asDict(ld["Offsets"]) ?? [:]
                    off["Top"] = -40.0
                    ld["Offsets"] = off
                    sl["LayoutData"] = ld
                    sb.node.slot = sl
                }
            }
        }
        // RenderOpacity 0 + SoftShow(.2).
        tree.setOpacity(tree.rootView, 0)
        tree.tickHandlers.append { [weak self] dt in self?.tick(dt) }
        G06ItemGetController.active.append(self)
        dgLog("G06 ItemGet info-only open title=\(title.prefix(40)) bottomMargin=40 fade=.2\n")
    }

    /// SoftTick lerp From 0 To 1 over FadeInSeconds .2 (DGScript.cpp 381-388).
    private func tick(_ dt: CGFloat) {
        guard infoOnly, !closed else { return }
        let step = min(max(dt, 0), 0.1)
        age = min(age + step, fadeSeconds)
        tree.setOpacity(tree.rootView, max(0, min(1, age / fadeSeconds)))
    }

    /// OkButton (ShowItemGet Close(S)) or the hover card's Unhover Close(Card).
    func close() {
        guard !closed else { return }
        closed = true
        tree.tickPaused = true
        tree.removeFromSuperview()
        let cb = onClose
        onClose = nil
        G06ItemGetController.active.removeAll { $0 === self }
        dgLog("G06 ItemGet closed infoOnly=\(infoOnly ? 1 : 0)\n")
        cb?()
    }

    var isOpen: Bool { !closed }
    var view: WBTreeView { tree }
}

// MARK: - Key items (WaitPickKeyItems item table / pick state)

/// Row prefix for a key bit: Bit == K_SILVER ? SYS_00KEY_01 : Bit == K_GOLD ? SYS_00KEY_02 : SYS_00KEY_03
/// (DGScript.cpp 988).
func g06KeyRow(_ bit: Int) -> String {
    if bit == K_SILVER { return "SYS_00KEY_01" }
    if bit == K_GOLD { return "SYS_00KEY_02" }
    return "SYS_00KEY_03"
}

/// Item/<row>_00 (name) and Item/<row>_01 (description).
func g06KeyItemTitle(_ bit: Int) -> String { g06Item(g06KeyRow(bit) + "_00") }
func g06KeyItemText(_ bit: Int) -> String { g06Item(g06KeyRow(bit) + "_01") }

/// Texture picked by WaitPickKeyItems for the world sprite (DGScript.cpp 977): GoldKey / SilverKey / GoddessKey.
func g06KeyItemAsset(_ bit: Int) -> String {
    if bit == K_GOLD { return "/Game/Bacchus/Art/Prop/Key/T_KEY_I_01_GoldKey" }
    if bit == K_SILVER { return "/Game/Bacchus/Art/Prop/Key/T_KEY_I_00_SilverKey" }
    return "/Game/Bacchus/Art/Prop/Key/T_KEY_I_02_GoddessKey"
}

/// WaitPickKeyItems pick (DGScript.cpp 995-996): G.keys |= Bit; G.keys_ever |= Bit;
/// if (Bit == K_FRAGMENT) G.unlocked |= 1 << D.ASTAQUILA; SE RewardKey.
@discardableResult
func g06PickKeyItem(_ bit: Int) -> Bool {
    guard bit != 0 else { return false }
    G.keys |= bit
    G.keys_ever |= bit
    if bit == K_FRAGMENT { G.unlocked |= 1 << D.ASTAQUILA }
    AudioEngine.shared.playSE("RewardKey", ui: true)
    dgLog("G06 KeyItem pick bit=\(bit) keys=\(G.keys) keys_ever=\(G.keys_ever) unlocked=\(G.unlocked)\n")
    return true
}

/// WaitPickKeyItems hover card for a key bit (DGScript.cpp 987-992).
@discardableResult
func g06ShowKeyItemInfo(host: UIView, bit: Int) -> G06ItemGetController? {
    G06ItemGetController(host: host, infoOnly: true, title: g06KeyItemTitle(bit), text: g06KeyItemText(bit))
}
