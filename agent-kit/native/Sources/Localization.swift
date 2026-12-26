import Foundation

// MARK: - Text tables (port of FDGData::Text / TextOf / SetLanguage, DGData.cpp 34-70, 147-161)

/// Single loader / lookup / formatter for the original game's text tables
/// (`Resources/text/<Table>.json`). Rules mirror the shipped code:
/// - a missing row logs `DG: no text <table>/<key>` and returns the key itself;
/// - lookup tries the active language, then `en`, then `ja` (case-insensitive columns);
/// - the first non-empty cell is used, `\r` is dropped and a literal `\n` becomes a newline;
/// - if a row exists but no candidate cell has text, the result is empty.
final class TextDB {
    static let shared = TextDB()
    private var tables: [String: JObj] = [:]
    private var tableLangs: [String: [String]] = [:]
    private var missingTables: Set<String> = []
    private var langCode = "en"
    private let lock = NSRecursiveLock()

    /// FDGData::SetLanguage. The original keeps GLang = code (and maps zh-hans/zh-hant for the
    /// system locale only); the port keeps the previous API contract that an empty code means "en".
    func setLanguage(_ code: String) {
        lock.lock(); defer { lock.unlock() }
        langCode = code.isEmpty ? "en" : code
    }

    /// FDGData::Language (e.g. "en", "ja", "zh-hans").
    var language: String { lock.lock(); defer { lock.unlock() }; return langCode }

    private func normTable(_ table: String) -> String {
        var name = table
        if name.hasPrefix("DA_LocalizeTextData_") { name = String(name.dropFirst("DA_LocalizeTextData_".count)) }
        return name
    }

    private func load(_ name: String) -> JObj? {
        if let r = tables[name] { return r }
        if missingTables.contains(name) { return nil }
        guard let d = Res.shared.dataJSON("text/\(name).json") as? JObj else {
            missingTables.insert(name)
            return nil
        }
        let r = (d["rows"] as? JObj) ?? [:]
        tables[name] = r
        tableLangs[name] = (d["langs"] as? [String]) ?? []
        return r
    }

    private func langIndex(_ langs: [String], _ code: String) -> Int? {
        langs.firstIndex { $0.caseInsensitiveCompare(code) == .orderedSame }
    }

    private func rowArray(_ name: String, _ key: String) -> [Any]? {
        guard let rows = load(name), let arr = rows[key] as? [Any] else { return nil }
        return arr
    }

    /// FDGData::HasText: the row exists in the table (independent of language cells).
    func hasText(table: String, key: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return rowArray(normTable(table), key) != nil
    }

    /// Raw loaded rows for a table (kept for compatibility with the previous TextDB API).
    func rows(_ table: String) -> JObj {
        lock.lock(); defer { lock.unlock() }
        return load(normTable(table)) ?? [:]
    }

    /// FDGData::Text. Returns the localized string, `key` when the row is missing, or "" when the
    /// row exists but has no text in the active language, English or Japanese.
    func text(table: String, key: String) -> String {
        lock.lock(); defer { lock.unlock() }
        let name = normTable(table)
        guard let arr = rowArray(name, key) else {
            dgLog("DG: no text \(name)/\(key)\n")
            return key
        }
        let langs = tableLangs[name] ?? []
        for code in [langCode, "en", "ja"] {
            guard let i = langIndex(langs, code), arr.indices.contains(i), let raw = arr[i] as? String, !raw.isEmpty else { continue }
            return raw.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\\n", with: "\n")
        }
        return ""
    }

    /// FDGData::TextOf: a JSON text property is either a plain string, a `{table,key}` object, or a
    /// `{src}` / `{inv}` object. Anything else resolves to empty text.
    func resolve(_ v: Any?) -> String {
        guard let v = v, !(v is NSNull) else { return "" }
        if let s = v as? String { return s }
        if let d = asDict(v) {
            if let t = d["table"] as? String, let k = d["key"] as? String {
                return text(table: t, key: k)
            }
            if let s = d["src"] as? String { return s }
            if let s = d["inv"] as? String { return s }
        }
        return ""
    }

    /// FText::Format with `{0}`, `{1}`, ... placeholders (`{{` / `}}` are literal braces).
    func format(_ fmt: String, _ args: [String]) -> String {
        var out = ""
        out.reserveCapacity(fmt.count)
        var i = fmt.startIndex
        while i < fmt.endIndex {
            let ch = fmt[i]
            if ch == "{" {
                let afterOpen = fmt.index(after: i)
                if afterOpen < fmt.endIndex && fmt[afterOpen] == "{" {
                    out.append("{"); i = fmt.index(after: afterOpen); continue
                }
                var j = afterOpen
                var digits = ""
                while j < fmt.endIndex && fmt[j] >= "0" && fmt[j] <= "9" {
                    digits.append(fmt[j]); j = fmt.index(after: j)
                }
                if !digits.isEmpty && j < fmt.endIndex && fmt[j] == "}" {
                    if let n = Int(digits), args.indices.contains(n) {
                        out += args[n]
                    } else {
                        out += String(fmt[i...j])
                    }
                    i = fmt.index(after: j)
                    continue
                }
            } else if ch == "}" {
                let afterClose = fmt.index(after: i)
                if afterClose < fmt.endIndex && fmt[afterClose] == "}" {
                    out.append("}"); i = fmt.index(after: afterClose); continue
                }
            }
            out.append(ch)
            i = fmt.index(after: i)
        }
        return out
    }
}
