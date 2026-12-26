import UIKit

// MARK: - G05: credits / staff roll (DGMenus.cpp:356-425 UDGCredits / UDGStaffRoll)
//
// Data: Resources/data/Game/EventScript/StaffRoll/<Data>.json (BCS_StaffRollDataAsset) +
//       Resources/data/Game/EventScript/StaffRoll/<RowsTable>.json (DataTable: "type" + "R0001"...).
// Layout (DGMenus.cpp:357-400):
//   * WB_Credits is the full screen (InputBlocker, Blur, Content, RollArea, ScrollColumn with
//     ScrollUpButton / ScrollBar / ScrollDownButton, FooterOverlay BackButton, WB_Common_Frame heading).
//   * A clipped canvas + VerticalBox "Roll" fills RollArea. Every data row key is sorted ascending
//     ("type" excluded). For each row:
//       Center non-empty: override with bUseImage -> image (AA_logo, ImageSize 543.33x160, centered);
//                         override -> centered line at Style.FontSize / Style.Color;
//                         otherwise centered heading 44pt, color (1,.85,.6) (HeadC).
//       Left/Right non-empty: two Fill columns, role 26pt color (.8,.75,.7) right-justified with
//                         right padding 30; name 32pt white left-justified with left padding 30.
//       otherwise: Spacer 1x32 (blank row).
//     Every row gets VerticalBoxSlot padding top/bottom 5; image rows are centered, others fill.
//   * Credits scroll: Wait starts 1.5 s, then Pos += dt*60; Up/Down buttons Pos -/+ 200 and Wait=2;
//     slider value V -> Pos = (1 - V) * M where M = max(0, RollHeight - AreaHeight).
//   * Staff roll (UDGStaffRoll, used for PlayStaffRoll): same screen/data but:
//     Age += dt; A = clamp(Age / max(1, TargetDurationSeconds - EndHoldSeconds), 0, 1);
//     Roll Y = lerp(AreaH, AreaH*0.5 - RollH + 40, A); done when Age > TargetDurationSeconds.
//     OnBack / SkipButton (silent once done) finish the roll; PlayStaffRoll then soft-hides with
//     FadeSeconds (default .5) and optionally waits it (Wait default true).
//
// The roll itself is drawn by StaffRollClipView inside the WB RollArea because WBNodeView has no
// clipping / auto-sized canvas-vertical-box combination; the rest of the screen is the real
// WB_Credits widget tree (buttons, slider, frame, blur, labels).

struct StaffRollCenterOverride {
    let text: String
    let useImage: Bool
    let imageAsset: String
    let imageSize: CGSize
    let fontSize: CGFloat
    let color: DGColor
}

struct StaffRollData {
    let assetName: String
    let rowsTable: String
    let rows: [(left: String, center: String, right: String)]
    let centerOverrides: [String: StaffRollCenterOverride]
    let targetDuration: CGFloat
    let endHold: CGFloat
    let skipButtonClass: String?

    static func load(asset rawAsset: String) -> StaffRollData? {
        let asset = Res.assetName(rawAsset)
        let base = "data/Game/EventScript/StaffRoll/"
        guard let a = Res.shared.dataJSON(base + asset + ".json") as? JObj else { return nil }
        let rowsTable = strv(a["RowsTable"]) ?? "DT_StaffRoll"
        guard let t = Res.shared.dataJSON(base + rowsTable + ".json") as? JObj else { return nil }

        var overrides: [String: StaffRollCenterOverride] = [:]
        for item in arrv(a["CenterOverrides"]) {
            guard let o = asDict(item), let text = strv(o["Text"]) else { continue }
            var imageSize = CGSize.zero
            if let z = asDict(o["ImageSize"]) {
                imageSize = CGSize(width: num(z["X"]), height: num(z["Y"]))
            }
            let style = asDict(o["Style"]) ?? [:]
            var color = DGColor.white
            if let c = asDict(style["Color"]) {
                // DGMenus.cpp:369 Col(): RGB only, alpha stays 1.
                color = DGColor(r: num(c["R"], 1), g: num(c["G"], 1), b: num(c["B"], 1), a: 1)
            }
            let imageAsset = strv(o["Image"]) ?? "AA_logo"   // DGMenus.cpp:382 always AA_logo
            overrides[text] = StaffRollCenterOverride(text: text,
                                                      useImage: boolv(o["bUseImage"], false),
                                                      imageAsset: imageAsset,
                                                      imageSize: imageSize,
                                                      fontSize: num(style["FontSize"], 44),
                                                      color: color)
        }

        var keys = t.keys.filter { $0 != "type" && $0 != "rows" && $0 != "RowsTable" }
        keys.sort()
        var rows: [(left: String, center: String, right: String)] = []
        for k in keys {
            guard let r = asDict(t[k]) else { continue }
            rows.append((strv(r["Left"]) ?? "", strv(r["Center"]) ?? "", strv(r["Right"]) ?? ""))
        }
        return StaffRollData(assetName: asset, rowsTable: rowsTable, rows: rows,
                             centerOverrides: overrides,
                             targetDuration: num(a["TargetDurationSeconds"], 120),
                             endHold: num(a["EndHoldSeconds"], 3),
                             skipButtonClass: strv(a["SkipButtonClass"]))
    }
}

private struct RollRow {
    enum Kind {
        case blank
        case center(text: String, font: UIFont, color: UIColor)
        case pair(left: String, right: String)
        case image(img: UIImage?, size: CGSize)
    }
    let kind: Kind
    let y: CGFloat
    let height: CGFloat
    let contentHeight: CGFloat
}

/// Clipped roll canvas. `offsetY` is the Roll canvas slot position (0 at area top; negative for
/// credits scrolling; positive/negative lerp for the auto-running staff roll).
final class StaffRollClipView: UIView {
    private let rows: [RollRow]
    let totalHeight: CGFloat
    let contentWidth: CGFloat
    var offsetY: CGFloat = 0 {
        didSet {
            if abs(offsetY - oldValue) > 0.001 { setNeedsDisplay() }
        }
    }

    // DGMenus.cpp:372 RoleC / NameC / HeadC
    private static let headingColor = DGColor(r: 1.0, g: 0.85, b: 0.6, a: 1)
    private static let roleColor = DGColor(r: 0.8, g: 0.75, b: 0.7, a: 1)
    private static let padV: CGFloat = 5

    init(data: StaffRollData, width: CGFloat) {
        let w = max(1, width)
        let built = StaffRollClipView.buildRows(data: data, width: w)
        self.rows = built.rows
        self.totalHeight = built.total
        self.contentWidth = w
        super.init(frame: .zero)
        backgroundColor = .clear
        isOpaque = false
        clearsContextBeforeDrawing = true
        contentMode = .redraw
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) { fatalError() }

    /// FDGData::Font(TEXT("Font_Main"), Size, TEXT("Main")); WBView renders Slate points at 4/3 px.
    private static func creditsFont(_ size: CGFloat) -> UIFont {
        FontBook.shared.font(path: "Font_Main", size: size * 4.0 / 3.0)
    }

    private static func attrs(_ font: UIFont, _ color: UIColor, align: NSTextAlignment) -> [NSAttributedString.Key: Any] {
        let ps = NSMutableParagraphStyle()
        ps.alignment = align
        ps.lineBreakMode = .byClipping
        return [.font: font, .foregroundColor: color, .paragraphStyle: ps]
    }

    private static func lineHeight(_ text: String, font: UIFont) -> CGFloat {
        if text.isEmpty { return 0 }
        let attrs: [NSAttributedString.Key: Any] = [.font: font]
        let br = (text as NSString).boundingRect(with: CGSize(width: 100000, height: 100000),
                                                 options: [.usesLineFragmentOrigin, .usesFontLeading],
                                                 attributes: attrs, context: nil)
        return ceil(br.height)
    }

    private static func buildRows(data: StaffRollData, width: CGFloat) -> (rows: [RollRow], total: CGFloat) {
        var out: [RollRow] = []
        var y: CGFloat = 0
        for r in data.rows {
            var kind: RollRow.Kind = .blank
            var contentH: CGFloat = 32
            if !r.center.isEmpty {
                if let o = data.centerOverrides[r.center] {
                    if o.useImage {
                        // DGMenus.cpp:380-384: image with DesiredSizeOverride = override ImageSize
                        let sz = (o.imageSize.width > 0 && o.imageSize.height > 0)
                            ? o.imageSize : CGSize(width: 543.33, height: 160)
                        kind = .image(img: Res.shared.image(asset: o.imageAsset), size: sz)
                        contentH = sz.height
                    } else {
                        // DGMenus.cpp:385: centered line with Style.FontSize / Style.Color
                        let font = creditsFont(o.fontSize)
                        kind = .center(text: r.center, font: font, color: o.color.ui)
                        contentH = lineHeight(r.center, font: font)
                    }
                } else {
                    // DGMenus.cpp:386: centered 44pt heading, HeadC
                    let font = creditsFont(44)
                    kind = .center(text: r.center, font: font, color: headingColor.ui)
                    contentH = lineHeight(r.center, font: font)
                }
            } else if !r.left.isEmpty || !r.right.isEmpty {
                // DGMenus.cpp:388-393: role 26 + name 32 in two Fill columns
                let lh = lineHeight(r.left, font: creditsFont(26))
                let rh = lineHeight(r.right, font: creditsFont(32))
                kind = .pair(left: r.left, right: r.right)
                contentH = max(lh, rh, 1)
            } else {
                // DGMenus.cpp:394: Spacer 1x32
                kind = .blank
                contentH = 32
            }
            let h = contentH + padV * 2
            out.append(RollRow(kind: kind, y: y, height: h, contentHeight: contentH))
            y += h
        }
        return (out, y)
    }

    private func drawLine(_ text: String, font: UIFont, color: UIColor, align: NSTextAlignment, in rect: CGRect) {
        guard !text.isEmpty, rect.width > 0 else { return }
        let a = StaffRollClipView.attrs(font, color, align: align)
        let str = text as NSString
        let br = str.boundingRect(with: CGSize(width: 100000, height: 100000),
                                  options: [.usesLineFragmentOrigin, .usesFontLeading],
                                  attributes: a, context: nil)
        let h = ceil(br.height)
        let y = rect.midY - h / 2
        str.draw(with: CGRect(x: rect.minX, y: y, width: rect.width, height: h + 4),
                 options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: a, context: nil)
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.saveGState()
        ctx.clip(to: bounds)
        for row in rows {
            let top = offsetY + row.y
            if top + row.height < bounds.minY - 1 { continue }
            if top > bounds.maxY + 1 { break }
            let content = CGRect(x: 0, y: top + StaffRollClipView.padV,
                                 width: bounds.width, height: row.contentHeight)
            switch row.kind {
            case .blank:
                break
            case .center(let text, let font, let color):
                drawLine(text, font: font, color: color, align: .center, in: content)
            case .pair(let left, let right):
                let half = bounds.width / 2
                let lr = CGRect(x: 0, y: content.minY, width: max(0, half - 30), height: content.height)
                let rr = CGRect(x: half + 30, y: content.minY,
                                width: max(0, bounds.width - half - 30), height: content.height)
                drawLine(left, font: StaffRollClipView.creditsFont(26),
                         color: StaffRollClipView.roleColor.ui, align: .right, in: lr)
                drawLine(right, font: StaffRollClipView.creditsFont(32),
                         color: UIColor.white, align: .left, in: rr)
            case .image(let img, let size):
                if let img = img {
                    img.draw(in: CGRect(x: (bounds.width - size.width) / 2, y: content.minY,
                                        width: size.width, height: size.height))
                }
            }
        }
        ctx.restoreGState()
    }
}

// MARK: - Credits screen controller

final class CreditsController {
    static let shared = CreditsController()

    private var tree: WBTreeView?
    private var clip: StaffRollClipView?
    private var data: StaffRollData?
    private var staffRoll = false
    private var pos: CGFloat = 0
    private var wait: CGFloat = 1.5
    private var age: CGFloat = 0
    private var dur: CGFloat = 120
    private var hold: CGFloat = 3
    private var done = false
    private var autoMode = false
    private var fading = false
    private var fadeT: CGFloat = 0
    private var fadeD: CGFloat = 0
    private var onFinish: (() -> Void)?
    private var waitForFade = true
    private var rollFadeSeconds: CGFloat = 0.5

    var isPresented: Bool { tree != nil }
    var isStaffRoll: Bool { staffRoll }

    private init() {}

    private func defaultRollData() -> String {
        if let d = WBStore.shared.raw("WB_Credits"), let defs = asDict(d["defaults"]), let rd = strv(defs["RollData"]) {
            return rd
        }
        return "DA_StaffRoll"
    }

    /// Title Button_Credits (DGMenus.cpp:179 opens WB_Credits with the default DA_StaffRoll).
    @discardableResult
    func presentCredits(on stage: UIView, asset: String? = nil) -> Bool {
        open(on: stage, asset: asset, staffRoll: false, fadeSeconds: 0, wait: false, autoMode: false, onFinish: nil)
    }

    /// DGScript PlayStaffRoll: DG_StaffRoll screen (UDGStaffRoll) with the given data asset.
    @discardableResult
    func presentStaffRoll(on stage: UIView, asset: String, fadeSeconds: CGFloat = 0.5, wait: Bool = true,
                          autoMode: Bool = false, onFinish: (() -> Void)? = nil) -> Bool {
        open(on: stage, asset: asset, staffRoll: true, fadeSeconds: fadeSeconds, wait: wait,
             autoMode: autoMode, onFinish: onFinish)
    }

    @discardableResult
    private func open(on stage: UIView, asset: String?, staffRoll: Bool, fadeSeconds: CGFloat, wait: Bool,
                      autoMode: Bool, onFinish: (() -> Void)?) -> Bool {
        let raw = (asset?.isEmpty == false) ? asset! : defaultRollData()
        let name = Res.assetName(raw)
        guard let d = StaffRollData.load(asset: name) else {
            dgLog("Credits: staff roll data \(name) missing\n")
            return false
        }
        guard let def = WBStore.shared.screen("WB_Credits") else {
            dgLog("Credits: WB_Credits layout missing\n")
            return false
        }
        teardown()

        let tree = WBTreeView(screen: def)
        tree.frame = stage.bounds
        stage.addSubview(tree)
        tree.relayout()
        guard let rollArea = tree.find("RollArea") else {
            tree.removeFromSuperview()
            return false
        }

        let clip = StaffRollClipView(data: d, width: max(1, rollArea.bounds.width))
        clip.frame = CGRect(origin: .zero, size: rollArea.bounds.size)
        clip.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        rollArea.clipsToBounds = true
        rollArea.addSubview(clip)

        tree.onClick("BackButton") { [weak self] in self?.onBack() }
        // DGMenus.cpp:398: ScrollUpButton Pos -= 200, Wait = 2; ScrollDownButton Pos += 200, Wait = 2.
        tree.onClick("ScrollUpButton") { [weak self] in self?.scroll(by: -200) }
        tree.onClick("ScrollDownButton") { [weak self] in self?.scroll(by: 200) }
        // DGMenus.cpp:399-401
        tree.onSliderChange = { [weak self] _, v in self?.sliderChanged(v) }
        if staffRoll {
            // UDGStaffRoll::Ready (DGMenus.cpp:416) binds OnClick("SkipButton", OnBack) and relabels
            // it with UI/SYS_05BTN_EVT_000. WB_Credits (the only credits tree in the shipped
            // resources; DG_StaffRoll.json is not exported) has no SkipButton child, so the exported
            // WB_Common_SkipButton component is attached at the bottom-right corner used by the other
            // skip overlays (DGMatch.cpp:332 AtCorner(1,1 anchors/alignment) + :346 -190,-170).
            if let skip = tree.addComponent("WB_Common_SkipButton", overrides: nil, fullStage: false) {
                skip.node.slot = ["t": "CanvasPanelSlot", "LayoutData": [
                    "Anchors": ["Minimum": [1.0, 1.0], "Maximum": [1.0, 1.0]],
                    "Alignment": [1.0, 1.0],
                    "Offsets": ["Left": -190.0, "Top": -170.0, "Right": 220.0, "Bottom": 60.0]
                ]]
                tree.relayout()
                if let scope = tree.find("SkipButton") {
                    tree.setLoc(scope, "LabelText", table: "UI", key: "SYS_05BTN_EVT_000")
                }
                tree.onClick("SkipButton") { [weak self] in self?.onBack() }
            }
        }
        tree.tickHandlers.append { [weak self] dt in self?.tick(dt) }

        self.tree = tree
        self.clip = clip
        self.data = d
        self.staffRoll = staffRoll
        self.pos = 0
        self.wait = 1.5
        self.age = 0
        self.dur = d.targetDuration
        self.hold = d.endHold
        self.done = false
        self.autoMode = autoMode
        self.fading = false
        self.fadeT = 0
        self.fadeD = 0
        self.onFinish = onFinish
        self.waitForFade = wait
        self.rollFadeSeconds = fadeSeconds
        clip.offsetY = staffRoll ? max(0, rollArea.bounds.height) : 0
        clip.setNeedsDisplay()
        dgLog("Credits: open \(name) staffRoll=\(staffRoll) area=\(Int(rollArea.bounds.width))x\(Int(rollArea.bounds.height)) rollH=\(Int(clip.totalHeight)) rows=\(d.rows.count)\n")
        return true
    }

    /// Remove the active screen without firing a staff-roll completion (Flow.clearStage / reset).
    func cancelAll() {
        teardown()
    }

    private func teardown() {
        tree?.tickHandlers.removeAll()
        tree?.removeFromSuperview()
        tree = nil
        clip = nil
        data = nil
        onFinish = nil
        fading = false
        done = false
        staffRoll = false
    }

    private func maxScroll() -> CGFloat {
        guard let clip = clip else { return 0 }
        return max(0, clip.totalHeight - clip.bounds.height)
    }

    private func applyCreditsOffset() {
        guard let tree = tree, let clip = clip, !staffRoll else { return }
        clip.offsetY = -pos
        let m = maxScroll()
        if m > 0 {
            let v = max(0, min(1, 1 - pos / m))
            if abs(num(tree.find("ScrollBar")?.node.props["Value"], -1) - v) > 0.0005 {
                tree.setProp("ScrollBar", "Value", v)
            }
        }
    }

    private func scroll(by delta: CGFloat) {
        // C++ binds +-200 to Pos and Wait = 2 in both modes; the staff roll tick recomputes its Y.
        pos += delta
        wait = 2
        if !staffRoll {
            pos = max(0, min(maxScroll(), pos))
            applyCreditsOffset()
        }
    }

    private func sliderChanged(_ v: CGFloat) {
        // DGMenus.cpp:401 Slid: Pos = (1 - V) * M; Wait = 2 (also bound in staff-roll mode, where the
        // tick ignores Pos, so only the state is updated there).
        let m = maxScroll()
        pos = (1 - max(0, min(1, v))) * m
        wait = 2
        applyCreditsOffset()
    }

    private func onBack() {
        if staffRoll {
            guard !done else { return }
            AudioEngine.shared.playSE("CancelSelected", ui: true)
            finishStaffRoll()
            return
        }
        // DGMenus.cpp:410
        AudioEngine.shared.playSE("CancelSelected", ui: true)
        teardown()
    }

    /// PlayStaffRoll is done (staff roll reached its duration, auto 6 s, or OnBack/SkipButton):
    /// SoftHide(FadeSeconds), then completion after FadeSeconds when Wait is true.
    private func finishStaffRoll() {
        guard !done else { return }
        done = true
        if rollFadeSeconds > 0 {
            fading = true
            fadeT = 0
            fadeD = rollFadeSeconds
            if !waitForFade {
                let cb = onFinish
                onFinish = nil
                cb?()
            }
        } else {
            finishTeardown()
        }
    }

    private func finishTeardown() {
        let cb = onFinish
        onFinish = nil
        teardown()
        cb?()
    }

    private func tick(_ dt: CGFloat) {
        guard let tree = tree, let clip = clip else { return }
        if fading {
            fadeT += dt
            let a = max(0, 1 - fadeT / max(0.0001, fadeD))
            tree.alpha = a
            if fadeT >= fadeD { finishTeardown() }
            return
        }
        if staffRoll {
            // UDGStaffRoll::Tick1 (DGMenus.cpp:418-424): no time passes until the roll and the area
            // have a real size.
            let H = clip.bounds.height
            let C = clip.totalHeight
            guard H >= 1 && C >= 1 else { return }
            age += dt
            let denom = max(CGFloat(1), dur - hold)
            let a = max(0, min(1, age / denom))
            let target = H + ((H * 0.5 - C + 40) - H) * a
            if abs(clip.offsetY - target) > 0.001 { clip.offsetY = target }
            // PlayStaffRoll (DGScript.cpp:966): bAuto ends the wait after 6 s; Age > Dur is bDone.
            if age > dur || (autoMode && age > 6) {
                finishStaffRoll()
            }
            return
        }
        // UDGCredits::Tick1 (DGMenus.cpp:402-409)
        let m = maxScroll()
        if wait > 0 { wait -= dt } else { pos += dt * 60 }
        pos = max(0, min(m, pos))
        clip.offsetY = -pos
        if m > 0 {
            let v = max(0, min(1, 1 - pos / m))
            if abs(num(tree.find("ScrollBar")?.node.props["Value"], -1) - v) > 0.0005 {
                tree.setProp("ScrollBar", "Value", v)
            }
        }
    }
}
