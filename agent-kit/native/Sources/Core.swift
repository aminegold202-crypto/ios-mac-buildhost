import UIKit
import CoreText
import CoreImage

// MARK: - JSON helpers
typealias JObj = [String: Any]

@inline(__always) func asDict(_ v: Any?) -> JObj? {
    if let d = v as? JObj { return d }
    if let s = v as? String, s.hasPrefix("{"), let data = s.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: data) as? JObj { return o }
    return nil
}
@inline(__always) func asArr(_ v: Any?) -> [Any]? {
    if let a = v as? [Any] { return a }
    if let s = v as? String, s.hasPrefix("["), let d = s.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [Any] { return o }
    return nil
}
@inline(__always) func num(_ v: Any?, _ def: CGFloat = 0) -> CGFloat {
    if let n = v as? NSNumber {
        if CFGetTypeID(n) == CFBooleanGetTypeID() { return n.boolValue ? 1 : 0 }
        return CGFloat(n.doubleValue)
    }
    if let s = v as? String { if let d = Double(s) { return CGFloat(d) } }
    return def
}
@inline(__always) func intv(_ v: Any?, _ def: Int = 0) -> Int { Int(num(v, CGFloat(def)).rounded()) }
@inline(__always) func boolv(_ v: Any?, _ def: Bool = false) -> Bool {
    if let n = v as? NSNumber {
        if CFGetTypeID(n) == CFBooleanGetTypeID() { return n.boolValue }
        return n.doubleValue != 0
    }
    if let s = v as? String { return s == "true" || s == "1" }
    return def
}
@inline(__always) func strv(_ v: Any?) -> String? { v as? String }
func dictv(_ v: Any?) -> JObj { asDict(v) ?? [:] }
func arrv(_ v: Any?) -> [Any] { asArr(v) ?? [] }
func vec2(_ v: Any?, _ def: CGPoint = .zero) -> CGPoint {
    guard let a = asArr(v), a.count >= 2 else { if let d = asDict(v) { return CGPoint(x: num(d["X"]), y: num(d["Y"])) }; return def }
    return CGPoint(x: num(a[0]), y: num(a[1]))
}
func padding(_ v: Any?) -> UIEdgeInsets {
    guard let d = asDict(v) else { return .zero }
    return UIEdgeInsets(top: num(d["Top"]), left: num(d["Left"]), bottom: num(d["Bottom"]), right: num(d["Right"]))
}

// MARK: - Color
struct DGColor {
    var r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat
    static let white = DGColor(r: 1, g: 1, b: 1, a: 1)
    static let black = DGColor(r: 0, g: 0, b: 0, a: 1)
    static let clear = DGColor(r: 0, g: 0, b: 0, a: 0)
    var ui: UIColor { UIColor(red: max(0, min(1, r)), green: max(0, min(1, g)), blue: max(0, min(1, b)), alpha: max(0, min(1, a))) }
    func mul(_ o: DGColor) -> DGColor { DGColor(r: r * o.r, g: g * o.g, b: b * o.b, a: a * o.a) }
    func withAlpha(_ x: CGFloat) -> DGColor { DGColor(r: r, g: g, b: b, a: x) }
    var key: String { String(format: "%.3f_%.3f_%.3f_%.3f", r, g, b, a) }
}
func parseColor(_ v: Any?, _ def: DGColor = .white) -> DGColor {
    if v == nil || v is NSNull { return def }
    if let d = asDict(v) {
        if let sc = d["SpecifiedColor"] { return parseColor(sc, def) }
        return def
    }
    if let a = asArr(v) {
        if a.isEmpty { return def }
        return DGColor(r: num(a[0]), g: a.count > 1 ? num(a[1]) : 0, b: a.count > 2 ? num(a[2]) : 0, a: a.count > 3 ? num(a[3]) : 1)
    }
    if let n = v as? NSNumber { let x = CGFloat(n.doubleValue); return DGColor(r: x, g: x, b: x, a: 1) }
    return def
}

// MARK: - Resource lookup
final class Res {
    static let shared = Res()
    let resRoot: String
    private var imageCache: [String: UIImage?] = [:]
    private var tintCache: [String: UIImage] = [:]
    private let ciContext = CIContext(options: nil)
    private var frameFiles: [String] = []
    private let lock = NSLock()

    init() {
        resRoot = Bundle.main.resourcePath ?? ""
        if let list = try? FileManager.default.contentsOfDirectory(atPath: resRoot + "/frames") { frameFiles = list.sorted() }
    }
    static func norm(_ s: String) -> String {
        let base = (s as NSString).lastPathComponent
        var out = ""
        var lastUnderscore = false
        for ch in base.lowercased().unicodeScalars {
            if (ch >= "a" && ch <= "z") || (ch >= "0" && ch <= "9") {
                out.unicodeScalars.append(ch); lastUnderscore = false
            } else if !lastUnderscore && !out.isEmpty {
                out.append("_"); lastUnderscore = true
            }
        }
        while out.hasSuffix("_") { out.removeLast() }
        return out
    }
    /// UE asset path or name -> normalized key
    static func assetName(_ path: String) -> String {
        var p = path
        if let dot = p.lastIndex(of: ".") , p[p.index(after: dot)...].allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" }) {
            // strip object suffix like ".AssetName"
            let head = String(p[..<dot]); if !head.isEmpty { p = head }
        }
        return (p as NSString).lastPathComponent
    }
    func image(asset: String?) -> UIImage? {
        guard var a = asset, !a.isEmpty else { return nil }
        a = Res.assetName(a)
        var k = Res.norm(a)
        if k.isEmpty { return nil }
        lock.lock(); defer { lock.unlock() }
        if let c = imageCache[k] { return c }
        var names = [k]
        if k.hasSuffix("_sprite") { names.append(String(k.dropLast(7))) }
        if k.hasSuffix("_0") { names.append(String(k.dropLast(2))) }
        var found: UIImage? = nil
        for n in names {
            let p = resRoot + "/img/" + n + ".png"
            if let im = UIImage(contentsOfFile: p) { found = im; break }
        }
        imageCache[k] = found
        return found
    }
    func tinted(_ img: UIImage, _ tint: DGColor) -> UIImage {
        let tr = max(0, min(1, tint.r)), tg = max(0, min(1, tint.g)), tb = max(0, min(1, tint.b))
        let key = "\(ObjectIdentifier(img).hashValue)|\(Int(tr * 255))_\(Int(tg * 255))_\(Int(tb * 255))"
        if let c = tintCache[key] { return c }
        // Slate brush TintColor / ColorAndOpacity multiplies RGB and keeps the art's alpha and shading
        // (the old destinationIn mask flattened opaque art such as cards into a flat tinted block).
        guard let cg = img.cgImage, let filter = CIFilter(name: "CIColorMatrix") else { return img }
        filter.setValue(CIImage(cgImage: cg), forKey: kCIInputImageKey)
        filter.setValue(CIVector(x: CGFloat(tr), y: 0, z: 0, w: 0), forKey: "inputRVector")
        filter.setValue(CIVector(x: 0, y: CGFloat(tg), z: 0, w: 0), forKey: "inputGVector")
        filter.setValue(CIVector(x: 0, y: 0, z: CGFloat(tb), w: 0), forKey: "inputBVector")
        filter.setValue(CIVector(x: 0, y: 0, z: 0, w: 1), forKey: "inputAVector")
        var out = img
        if let ci = filter.outputImage, let cgi = ciContext.createCGImage(ci, from: ci.extent) {
            out = UIImage(cgImage: cgi, scale: img.scale, orientation: img.imageOrientation)
        }
        tintCache[key] = out
        return out
    }
    func frames(prefix: String) -> [UIImage] {
        // frame files were staged as "<dir>_<original name>"; prefix e.g. "frames_title_" or "frames2_T_PRERENDER_TITLE_"
        var out: [UIImage] = []
        for f in frameFiles where f.hasPrefix(prefix) {
            if let im = UIImage(contentsOfFile: resRoot + "/frames/" + f) { out.append(im) }
        }
        return out
    }
    func dataJSON(_ rel: String) -> Any? {
        guard let d = try? Data(contentsOf: URL(fileURLWithPath: resRoot + "/" + rel)) else { return nil }
        return try? JSONSerialization.jsonObject(with: d)
    }
    /// G14 memory-warning safeguard: decoded images/textures are re-loadable from the bundle;
    /// drop them so the system can reclaim the memory. (Gameplay rules/state are untouched.)
    func trimCaches() {
        lock.lock()
        imageCache.removeAll()
        tintCache.removeAll()
        lock.unlock()
    }
}

// MARK: - Fonts (DGData.cpp:73-128)
final class FontBook {
    static let shared = FontBook()
    private var psByStem: [String: String] = [:]
    private var cache: [String: UIFont] = [:]

    init() {
        let dir = (Bundle.main.resourcePath ?? "") + "/fonts"
        if let files = try? FileManager.default.contentsOfDirectory(atPath: dir) {
            for f in files where f.hasSuffix(".ttf") || f.hasSuffix(".otf") {
                let url = URL(fileURLWithPath: dir + "/" + f)
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
                if let descs = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor], let d = descs.first,
                   let ps = CTFontDescriptorCopyAttribute(d, kCTFontNameAttribute) as? String {
                    let stem = (f as NSString).deletingPathExtension.lowercased()
                    psByStem[stem] = ps
                }
            }
        }
    }
    /// FDGData::Font uses FPaths::GetCleanFilename on the asset path ("Font_Main", "MiSans-Demibold_Font", ...).
    private func cleanName(_ path: String?) -> String {
        guard let p = path, !p.isEmpty else { return "" }
        var s = (p as NSString).lastPathComponent
        if let colon = s.firstIndex(of: ":") { s = String(s[..<colon]) }
        if s.hasSuffix(".ttf") || s.hasSuffix(".otf") { s = (s as NSString).deletingPathExtension }
        return s
    }
    func font(path: String?, size: CGFloat) -> UIFont {
        let name = cleanName(path)
        if name == "Font_Main" || name == "Font_Heading" {
            let lang = TextDB.shared.language.lowercased()
            let key = "c|\(name)|\(lang)|\(size)"
            if let f = cache[key] { return f }
            let f = compositeFont(name, lang: lang, size: size)
            cache[key] = f
            return f
        }
        return singleFont(name: name, size: size)
    }
    /// FDGData::Font else-branch: strip a trailing `_Font` and use that one face.
    private func singleFont(name: String, size: CGFloat) -> UIFont {
        var stem = name
        if stem.hasSuffix("_Font") { stem = String(stem.dropLast(5)) }
        let low = stem.isEmpty ? "oswald-medium" : stem.lowercased()
        let key = "s|\(low)|\(size)"
        if let f = cache[key] { return f }
        let ps = psByStem[low] ?? psByStem["oswald-medium"] ?? "Helvetica"
        let f = UIFont(name: ps, size: size) ?? UIFont.systemFont(ofSize: size)
        cache[key] = f
        return f
    }
    /// The two composite font assets of DGData.cpp:90-128: primary face + ordered sub-fonts.
    /// The original selects sub-fonts by culture and character range. A UIKit descriptor cascade
    /// has neither, so the active language's CJK/Thai/Korean face is listed first and the other
    /// bundled faces follow in the original order; missing faces are left to UIKit's system cascade.
    private func compositeFont(_ name: String, lang: String, size: CGFloat) -> UIFont {
        let heading = name == "Font_Heading"
        let latin = heading ? "NotoSerif-Black" : "Oswald-Medium"
        let jp = heading ? "NotoSerifJP-Black" : "ShipporiAntiqueB1-Regular"
        let zhHans = heading ? "NotoSerifSC-Black" : "MiSans-Demibold"
        let zhHant = heading ? "NotoSerifTC-Black" : "MiSansTC-Demibold"
        let korean = heading ? "NotoSerifKR-Black" : "MinSans-SemiBold"
        let thai = heading ? "NotoSerifThai-Black" : "MiSansThai-Demibold"

        var order: [String] = []
        if !heading { order.append("MinSans-SemiBold") } // arrows 25B6/25C0 the other faces lack
        switch lang {
        case "ja": order += [jp, zhHans, zhHant, korean, thai]
        case "zh-hans": order += [zhHans, jp, zhHant, korean, thai]
        case "zh-hant": order += [zhHant, jp, zhHans, korean, thai]
        case "ko": order += [korean, jp, zhHans, zhHant, thai]
        case "th": order += [thai, jp, zhHans, zhHant, korean]
        default: order += [jp, zhHans, zhHant, korean, thai]
        }
        if !heading { order += ["NotoSansSymbols", "NotoEmoji", "NotoSerifTibetan"] }
        order += [jp, "MiSans-Demibold"] // language-name ranges, then the fallback typeface

        var seen = Set<String>()
        var primaryPS: String? = nil
        if let ps = psByStem[latin.lowercased()] { primaryPS = ps; seen.insert(ps) }
        var cascade: [UIFontDescriptor] = []
        for face in order {
            guard let ps = psByStem[face.lowercased()], !seen.contains(ps) else { continue }
            seen.insert(ps)
            cascade.append(UIFontDescriptor(fontAttributes: [.name: ps]))
        }
        let base: UIFontDescriptor
        if let ps = primaryPS {
            base = UIFontDescriptor(fontAttributes: [.name: ps])
        } else {
            base = UIFont.systemFont(ofSize: size).fontDescriptor
        }
        if !cascade.isEmpty {
            return UIFont(descriptor: base.addingAttributes([.cascadeList: cascade]), size: size)
        }
        return UIFont(descriptor: base, size: size)
    }
    func fontFromProp(_ fp: Any?, size: CGFloat? = nil) -> UIFont {
        if let s = fp as? String {
            // "Font_Main:Default:30.0" style
            let parts = s.split(separator: ":").map(String.init)
            let path = parts.first ?? "Font_Main"
            var sz: Double = 24
            if let s = size { sz = Double(s) } else if parts.count > 2, let d = Double(parts[2]) { sz = d }
            return font(path: path, size: CGFloat(sz))
        }
        let d = asDict(fp) ?? [:]
        let sz = size ?? (d["Size"] != nil ? num(d["Size"], 24) : 24)
        return font(path: strv(d["FontObject"]), size: sz)
    }
}
