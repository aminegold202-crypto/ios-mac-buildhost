import Foundation
import simd

// MARK: - Script data model (DGScript.cpp / DGDirector.h FDGCmd)

struct ScriptPickArm {
    let weight: Double
    let to: Int
}

/// One entry of a `CS_*` script array in `Resources/data/Scripts.json`.
/// JSON form: `["goto", n]`, `["unless", cond, n]`, `["pick", [[weight, to], ...]]`
/// or `["do", opcode, [positional...], {named...}]`.
struct ScriptCmd {
    enum Kind {
        case op
        case goto
        case unless
        case pick
    }

    let kind: Kind
    /// Opcode name for `.op` (DGScript.cpp:191 `C->C = O[1]`).
    let name: String
    /// Positional arguments (DGScript.cpp:191 `C->P = O[2]`).
    let pos: [Any]
    /// Named arguments (DGScript.cpp:191 `C->N = O[3]`).
    let named: JObj
    /// Branch target for `.goto` / `.unless`; first arm target for `.pick`.
    let target: Int
    /// Condition expression for `.unless` (DGScript.cpp:184).
    let cond: String
    /// Weighted branch table for `.pick` (DGScript.cpp:185-189).
    let picks: [ScriptPickArm]

    /// `FDGCmd::Get`: named fields win over positional arguments (DGScript.cpp:52).
    func raw(_ index: Int = -1, _ field: String = "") -> Any? {
        if !field.isEmpty, let v = named[field], !(v is NSNull) { return v }
        if index >= 0, index < pos.count {
            let v = pos[index]
            if !(v is NSNull) { return v }
        }
        return nil
    }

    func has(_ index: Int = -1, _ field: String = "") -> Bool { raw(index, field) != nil }

    /// `FDGCmd::F` (DGScript.cpp:53).
    func f(_ index: Int = -1, _ field: String = "", _ def: Double = 0) -> Double {
        guard let v = raw(index, field) else { return def }
        return Double(num(v, CGFloat(def)))
    }

    func i(_ index: Int = -1, _ field: String = "", _ def: Int = 0) -> Int {
        guard let v = raw(index, field) else { return def }
        return Int(num(v, CGFloat(def)).rounded())
    }

    /// `FDGCmd::B`: bool, or a number != 0 (DGScript.cpp:54).
    func b(_ index: Int = -1, _ field: String = "", _ def: Bool = false) -> Bool {
        guard let v = raw(index, field) else { return def }
        if let n = v as? NSNumber {
            if CFGetTypeID(n) == CFBooleanGetTypeID() { return n.boolValue }
            return n.doubleValue != 0
        }
        if let s = v as? String { return s == "true" || s == "1" }
        return def
    }

    /// `FDGCmd::S`: asset path dict (`{"asset": "..."}`) or a plain string (DGScript.cpp:51,55).
    func s(_ index: Int = -1, _ field: String = "") -> String {
        guard let v = raw(index, field) else { return "" }
        if let d = asDict(v), let a = strv(d["asset"]) { return a }
        if let s = v as? String { return s }
        return ""
    }

    /// `FDGCmd::V` (DGScript.cpp:57).
    func v(_ index: Int = -1, _ field: String = "", _ def: SIMD3<Float> = .zero) -> SIMD3<Float> {
        guard let d = asDict(raw(index, field)) else { return def }
        return SIMD3<Float>(Float(num(d["X"])), Float(num(d["Y"])), Float(num(d["Z"])))
    }

    /// `FDGCmd::V2` (DGScript.cpp:58).
    func v2(_ index: Int = -1, _ field: String = "", _ def: CGPoint = .zero) -> CGPoint {
        guard let d = asDict(raw(index, field)) else { return def }
        return CGPoint(x: num(d["X"]), y: num(d["Y"]))
    }

    /// `FDGCmd::R`: FRotator is (Pitch, Yaw, Roll) (DGScript.cpp:59).
    func r(_ index: Int = -1, _ field: String = "", _ def: SIMD3<Float> = .zero) -> SIMD3<Float> {
        guard let d = asDict(raw(index, field)) else { return def }
        return SIMD3<Float>(Float(num(d["Pitch"])), Float(num(d["Yaw"])), Float(num(d["Roll"])))
    }

    /// `TextArg` (DGScript.cpp:60-65): `{"st": ["DA_LocalizeTextData_<Table>", "<KEY>"]}` resolves
    /// through TextDB; anything else is a plain string. Returns the voice key separately.
    static func textArg(_ v: Any?) -> (text: String, key: String?) {
        if let d = asDict(v), let st = asArr(d["st"]), st.count == 2,
           let table = strv(st[0]), let key = strv(st[1]) {
            // Phone TextDB.text(table:key:) returns the key itself when the row is missing
            // (same as FDGData::Text in DGData.cpp), or "" when the row exists without text.
            return (TextDB.shared.text(table: table, key: key), key)
        }
        if let s = v as? String { return (s, nil) }
        if let n = v as? NSNumber { return (n.stringValue, nil) }
        return ("", nil)
    }

    /// `FDGCmd::T` (DGScript.cpp:66).
    func t(_ index: Int = -1, _ field: String = "") -> (text: String, key: String?) {
        ScriptCmd.textArg(raw(index, field))
    }

    /// `FDGCmd::Texts` (DGScript.cpp:67).
    func texts(_ index: Int = -1, _ field: String = "") -> [String] {
        guard let arr = asArr(raw(index, field)) else { return [] }
        return arr.map { ScriptCmd.textArg($0).text }
    }

    /// Raw string list used by Help / Items / Choices helpers.
    func strings(_ index: Int = -1, _ field: String = "") -> [String] {
        guard let arr = asArr(raw(index, field)) else { return [] }
        return arr.map { strv($0) ?? "" }
    }

    func items(_ index: Int = -1, _ field: String = "") -> [JObj] {
        guard let arr = asArr(raw(index, field)) else { return [] }
        return arr.map { asDict($0) ?? [:] }
    }
}

// MARK: - Script library

/// Loads and caches `Resources/data/Scripts.json` (`CS_*` command arrays).
final class ScriptLib {
    static let shared = ScriptLib()
    private var cache: [String: [ScriptCmd]]? = nil
    private let lock = NSLock()

    private func load() -> [String: [ScriptCmd]] {
        lock.lock(); defer { lock.unlock() }
        if let c = cache { return c }
        var out: [String: [ScriptCmd]] = [:]
        let raw = Res.shared.dataJSON("data/Scripts.json") ?? Res.shared.dataJSON("Scripts.json")
        if let d = raw as? JObj {
            for (name, value) in d {
                guard let arr = value as? [Any] else { continue }
                var cmds: [ScriptCmd] = []
                cmds.reserveCapacity(arr.count)
                for entry in arr {
                    guard let e = entry as? [Any], let kind = e.first as? String else { continue }
                    switch kind {
                    case "goto":
                        let to = e.count > 1 ? intv(e[1]) : 0
                        cmds.append(ScriptCmd(kind: .goto, name: "", pos: [], named: [:], target: to, cond: "", picks: []))
                    case "unless":
                        let cond = e.count > 1 ? (strv(e[1]) ?? "") : ""
                        let to = e.count > 2 ? intv(e[2]) : 0
                        cmds.append(ScriptCmd(kind: .unless, name: "", pos: [], named: [:], target: to, cond: cond, picks: []))
                    case "pick":
                        var arms: [ScriptPickArm] = []
                        if e.count > 1, let list = e[1] as? [Any] {
                            for arm in list {
                                guard let p = arm as? [Any], p.count >= 2 else { continue }
                                arms.append(ScriptPickArm(weight: Double(num(p[0], 1)), to: intv(p[1])))
                            }
                        }
                        let first = arms.first?.to ?? 0
                        cmds.append(ScriptCmd(kind: .pick, name: "", pos: [], named: [:], target: first, cond: "", picks: arms))
                    default:
                        // ["do", opcode, [pos...], {named...}]
                        let op = e.count > 1 ? (strv(e[1]) ?? kind) : kind
                        let pos = e.count > 2 ? (e[2] as? [Any] ?? []) : []
                        let named = e.count > 3 ? (asDict(e[3]) ?? [:]) : [:]
                        cmds.append(ScriptCmd(kind: .op, name: op, pos: pos, named: named, target: 0, cond: "", picks: []))
                    }
                }
                out[name] = cmds
            }
        }
        cache = out
        return out
    }

    func script(_ name: String) -> [ScriptCmd]? { load()[name] }

    func has(_ name: String) -> Bool { load()[name] != nil }

    func names() -> [String] { load().keys.sorted() }

    func reload() {
        lock.lock(); cache = nil; lock.unlock()
    }
}
