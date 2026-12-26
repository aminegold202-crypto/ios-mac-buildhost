import Foundation
import simd

// MARK: - Script values and arguments (DGScript.cpp FVal / FDGArgs)

/// `FDGDirector::FVal`: a number or a string; truthiness is `N != 0` or `!S.IsEmpty()`.
struct ScriptVal {
    var num: Double = 0
    var text: String? = nil

    static func number(_ n: Double) -> ScriptVal { ScriptVal(num: n, text: nil) }
    static func string(_ s: String) -> ScriptVal { ScriptVal(num: 0, text: s) }

    var isString: Bool { text != nil }
    var stringValue: String { text ?? "" }
    var isTrue: Bool { if let s = text { return !s.isEmpty }; return num != 0 }
}

/// `FDGArgs` (DGDirector.h:24): per-run values, start time, shared run id, inner flag.
final class ScriptArgs {
    var v: [String: Double]
    let start: Double
    let run: Int
    let inner: Bool

    init(v: [String: Double] = [:], start: Double, run: Int, inner: Bool) {
        self.v = v
        self.start = start
        self.run = run
        self.inner = inner
    }
}

/// One suspended `Run` invocation (DGScript.cpp:174-195).
final class ScriptFrame {
    let name: String
    let cmds: [ScriptCmd]
    let args: ScriptArgs
    var pc: Int = 0
    let inner: Bool

    init(name: String, cmds: [ScriptCmd], args: ScriptArgs, inner: Bool) {
        self.name = name
        self.cmds = cmds
        self.args = args
        self.inner = inner
    }
}

// MARK: - Host protocol

/// Scene-side implementation of `DoNow` / `Do` (DGScript.cpp:726-1000).
/// `rtPerform` returns true when it took ownership of the command. Synchronous commands call
/// `done()` before returning; asynchronous commands keep `done` and call it when finished.
protocol ScriptHost: AnyObject {
    func rtLog(_ message: String)
    func rtPerform(_ cmd: ScriptCmd, script: String, pc: Int, rt: ScriptRuntime, done: @escaping () -> Void) -> Bool
    func rtFinished(_ script: String, rt: ScriptRuntime)
}

// MARK: - Condition parser (DGScript.cpp:196-230)

/// Recursive-descent evaluator for the `unless` condition grammar:
/// Or := And ("||" And)*; And := Cmp ("&&" Cmp)*; Cmp := Not (op Not)?;
/// Not := "!" Not | Atom; Atom := "(" Or ")" | number | Identifier ("(" args ")")?.
private final class ScriptCondParser {
    let tokens: [String]
    var p: Int = 0
    let rt: ScriptRuntime
    let args: ScriptArgs

    init(tokens: [String], rt: ScriptRuntime, args: ScriptArgs) {
        self.tokens = tokens
        self.rt = rt
        self.args = args
    }

    static func tokenize(_ e: String) -> [String] {
        var out: [String] = []
        let chars = Array(e)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c == " " || c == "\t" || c == "\n" || c == "\r" { i += 1; continue }
            if c.isLetter || c.isNumber || c == "_" || c == "." {
                var j = i + 1
                while j < chars.count {
                    let d = chars[j]
                    if d.isLetter || d.isNumber || d == "_" || d == "." { j += 1 } else { break }
                }
                out.append(String(chars[i..<j]))
                i = j
                continue
            }
            if i + 1 < chars.count {
                let two = String(chars[i...i + 1])
                if two == "&&" || two == "||" || two == "==" || two == ">=" || two == "<=" || two == "!=" {
                    out.append(two)
                    i += 2
                    continue
                }
            }
            out.append(String(c))
            i += 1
        }
        return out
    }

    func parse() -> Bool { return orExpr().isTrue }

    private func isTok(_ s: String) -> Bool {
        if p < tokens.count && tokens[p] == s { p += 1; return true }
        return false
    }

    private func orExpr() -> ScriptVal {
        var v = andExpr()
        while isTok("||") {
            let r = andExpr()
            v = .number((v.isTrue || r.isTrue) ? 1 : 0)
        }
        return v
    }

    private func andExpr() -> ScriptVal {
        var v = cmpExpr()
        while isTok("&&") {
            let r = cmpExpr()
            v = .number((v.isTrue && r.isTrue) ? 1 : 0)
        }
        return v
    }

    private func cmpExpr() -> ScriptVal {
        let l = notExpr()
        for op in ["==", ">=", "<=", "!=", ">", "<"] {
            if isTok(op) {
                let r = notExpr()
                if l.isString || r.isString {
                    // DGScript.cpp:222: string compare only supports == (other operators return
                    // true iff the strings differ, matching the C++ `(L.S == R.S) == (O == "==")`).
                    return .number(((l.stringValue == r.stringValue) == (op == "==")) ? 1 : 0)
                }
                let a = l.num, b = r.num
                let res: Bool
                switch op {
                case "==": res = a == b
                case "!=": res = a != b
                case ">=": res = a >= b
                case "<=": res = a <= b
                case ">": res = a > b
                default: res = a < b
                }
                return .number(res ? 1 : 0)
            }
        }
        return l
    }

    private func notExpr() -> ScriptVal {
        if isTok("!") {
            let v = notExpr()
            return .number(v.isTrue ? 0 : 1)
        }
        return atom()
    }

    private func atom() -> ScriptVal {
        if isTok("(") {
            let v = orExpr()
            _ = isTok(")")
            return v
        }
        guard p < tokens.count else { return .number(0) }
        let id = tokens[p]
        p += 1
        if let first = id.first, first.isNumber {
            return .number(Double(id) ?? 0)
        }
        var params: [String] = []
        if isTok("(") {
            while p < tokens.count && tokens[p] != ")" {
                if tokens[p] != "," { params.append(tokens[p]) }
                p += 1
            }
            _ = isTok(")")
        }
        return rt.value(id, params, args)
    }
}

// MARK: - Runtime (DGScript.cpp Run + DoNow/Do dispatch)

/// Step-driven interpreter for `Scripts.json` command arrays.
/// The runtime owns control flow (`goto`, `unless`, `pick`), `RunScript`, `Wait` and
/// `WaitScriptTime`; every other `do` opcode is dispatched to `ScriptHost.rtPerform`.
final class ScriptRuntime {
    weak var host: ScriptHost?

    /// Last answered choice / picked glass result (`UDGDirector::Result`).
    var result: Int = 0
    /// Scene skip flag (`UDGDirector::bSkip`); cuts timers/dialogue short.
    var skip: Bool = false
    /// Test/automatic mode (`-DGAuto` / `DG_AUTO`).
    var autoMode: Bool = ProcessInfo.processInfo.environment["DG_AUTO"] != nil
    /// Identifier for the event run; forwarded to `rtFinished` and logged with errors.
    var eventId: String = ""
    /// Host values referenced by `Value` (`bOverkill`, `bSealed`, `SearchResumed`, `RabbitHasMemo`).
    var flags: [String: Double] = [:]
    /// Called after the root script finishes (before `rtFinished` returns).
    var onFinish: ((String) -> Void)?

    private(set) var started = false
    private(set) var finished = true
    private(set) var frames: [ScriptFrame] = []
    private(set) var rootName = ""
    private(set) var runCounter = 0

    private var pumping = false
    private var waiting = false
    private var gen = 0
    private var waitTimer: Timer?
    private var waitToken = 0

    // MARK: lifecycle

    @discardableResult
    func start(script: String, eventId: String = "", args: [String: Double] = [:]) -> Bool {
        stop()
        self.eventId = eventId
        rootName = script
        skip = false
        waiting = false
        finished = false
        started = true
        runCounter += 1
        let now = ProcessInfo.processInfo.systemUptime
        guard let cmds = ScriptLib.shared.script(script) else {
            host?.rtLog("DGRuntime: no script \(script)")
            finishRoot()
            return false
        }
        let a = ScriptArgs(v: args, start: now, run: runCounter, inner: false)
        frames = [ScriptFrame(name: script, cmds: cmds, args: a, inner: false)]
        host?.rtLog("DGRuntime: script \(script) (\(cmds.count) cmds) event=\(eventId)")
        pump()
        return true
    }

    /// Breaks off the current run without firing completion callbacks (`Run` destructor equivalent).
    func stop() {
        gen += 1
        waitToken += 1
        waitTimer?.invalidate()
        waitTimer = nil
        frames.removeAll()
        waiting = false
        pumping = false
        started = false
        finished = true
    }

    func log(_ message: String) {
        host?.rtLog("DGRuntime: \(message)")
    }

    private func finishRoot() {
        let name = rootName
        frames.removeAll()
        waitTimer?.invalidate()
        waitTimer = nil
        waiting = false
        started = false
        finished = true
        let h = host
        let cb = onFinish
        h?.rtFinished(name, rt: self)
        cb?(name)
    }

    // MARK: execution

    /// Runs commands until the current frame waits for an asynchronous host operation/timer,
    /// finishes, or a re-entrant `done()` callback needs to drive the loop again.
    func pump() {
        if pumping { return }
        pumping = true
        defer { pumping = false }
        while !finished && !frames.isEmpty && !waiting {
            let f = frames[frames.count - 1]
            if f.pc < 0 || f.pc >= f.cmds.count {
                frames.removeLast()
                if frames.isEmpty {
                    finishRoot()
                    break
                }
                continue
            }
            let cmd = f.cmds[f.pc]
            switch cmd.kind {
            case .goto:
                f.pc = cmd.target
            case .unless:
                f.pc = evalCond(cmd.cond, args: f.args) ? f.pc + 1 : cmd.target
            case .pick:
                var sum = 0.0
                for arm in cmd.picks { sum += arm.weight }
                var r = Double(frand()) * sum
                var to = cmd.picks.first?.to ?? (f.pc + 1)
                for arm in cmd.picks {
                    to = arm.to
                    r -= arm.weight
                    if r < 0 { break }
                }
                f.pc = to
            case .op:
                let opName = cmd.name
                let opPC = f.pc
                let frameName = f.name
                let frameArgs = f.args
                f.pc += 1

                if opName == "RunScript" {
                    let child = cmd.s(0, "Script")
                    if child.isEmpty {
                        host?.rtLog("DGRuntime: RunScript with empty name at \(frameName)#\(opPC)")
                        continue
                    }
                    guard let cmds = ScriptLib.shared.script(child) else {
                        host?.rtLog("DG: no script \(child) (called from \(frameName)#\(opPC))")
                        continue
                    }
                    let a = ScriptArgs(v: frameArgs.v, start: frameArgs.start, run: frameArgs.run, inner: true)
                    frames.append(ScriptFrame(name: child, cmds: cmds, args: a, inner: true))
                    continue
                }

                if opName == "Wait" || opName == "WaitScriptTime" {
                    let seconds: Double
                    if opName == "Wait" {
                        seconds = cmd.f(0, "Seconds", 1)
                    } else {
                        // WaitScriptTime ends at args.Start + Seconds (DGScript.cpp:865), not now + Seconds.
                        seconds = max(0, frameArgs.start + cmd.f(0, "Seconds", 0) - ProcessInfo.processInfo.systemUptime)
                    }
                    if skip || seconds <= 0 { continue }
                    waiting = true
                    scheduleWait(seconds) { [weak self] in
                        guard let self = self, !self.finished else { return }
                        self.waiting = false
                        self.pump()
                    }
                    break
                }

                guard let h = host else {
                    waiting = false
                    continue
                }
                let myGen = gen
                let done: () -> Void = { [weak self] in
                    guard let self = self, self.gen == myGen else { return }
                    if !self.waiting { return }
                    self.waiting = false
                    if !self.pumping { self.pump() }
                }
                waiting = true
                let handled = h.rtPerform(cmd, script: frameName, pc: opPC, rt: self, done: done)
                if !handled {
                    // Never silently skip: log script id + pc + opcode and continue with the next command.
                    h.rtLog("DGRuntime: unsupported opcode \(opName) at \(frameName)#\(opPC)")
                    waiting = false
                    continue
                }
                if waiting {
                    // Host kept `done` for later; leave the pump loop.
                    break
                }
                // Synchronous completion (possibly via done() inside rtPerform): keep going.
                continue
            }
        }
    }

    private func scheduleWait(_ seconds: Double, _ done: @escaping () -> Void) {
        waitTimer?.invalidate()
        waitToken += 1
        let token = waitToken
        let myGen = gen
        let start = ProcessInfo.processInfo.systemUptime
        let dur = dgFast ? min(seconds, 0.05) : seconds
        let t = Timer(timeInterval: 0.03, repeats: true) { [weak self] timer in
            guard let self = self else { timer.invalidate(); return }
            if self.gen != myGen || self.waitToken != token { timer.invalidate(); return }
            if self.skip || ProcessInfo.processInfo.systemUptime - start >= dur {
                timer.invalidate()
                self.waitTimer = nil
                if self.gen == myGen { done() }
            }
        }
        waitTimer = t
        RunLoop.main.add(t, forMode: .common)
    }

    // MARK: conditions and values

    func evalCond(_ expr: String, args: ScriptArgs) -> Bool {
        let toks = ScriptCondParser.tokenize(expr)
        if toks.isEmpty { return false }
        return ScriptCondParser(tokens: toks, rt: self, args: args).parse()
    }

    /// `UDGDirector::Value` (DGScript.cpp:234-272) + `SearchValue` (DGSearch.cpp:395-406).
    func value(_ id: String, _ params: [String], _ args: ScriptArgs?) -> ScriptVal {
        let p0 = params.first ?? ""
        let n0 = Int(p0) ?? 0
        func N(_ x: Bool) -> ScriptVal { .number(x ? 1 : 0) }
        func N(_ x: Int) -> ScriptVal { .number(Double(x)) }
        func N(_ x: Double) -> ScriptVal { .number(x) }

        switch id {
        case "ArgInt", "ArgBool":
            return N(args?.v[p0] ?? 0)
        case "ResultIndex":
            return N(result)
        case "ChallengeMode":
            return N(G.challenge)
        case "DemoBuild":
            return N(0)
        case "GameLevel":
            return N(G.level)
        case "FamTableLevel":
            return N(fam_table_level())
        case "CurrentPhase":
            return N(G.f_phase)
        case "CurrentTurn":
            return N(G.turn)
        case "FamAlcoholPercent":
            return N(G.f_max > 0 ? 100.0 * Double(G.f_alc) / Double(G.f_max) : 0)
        case "RemainLife":
            return N(G.lives)
        case "EndingAchieved":
            return N((G.endings >> n0) & 1)
        case "EndingReachedThisRun":
            return N((G.endings_run >> n0) & 1)
        case "HasKey":
            return N((G.keys & valueKeyBit(p0)) != 0)
        case "EverAcquiredKey":
            return N((G.keys_ever & valueKeyBit(p0)) != 0)
        case "LevelAdvanced":
            return N(G.level_advanced)
        case "AfterRetry":
            return N(G.retry)
        case "SeenFirstPlayHelp":
            return N(G.seen_opening || autoMode)
        case "FamInRoom":
            return N(G.fam_in_room)
        case "FamRoomMorningTalk":
            return N(G.morning_talk)
        case "TrickOveruse":
            return N(G.cooloff_uses >= 3)
        case "FamOverkill":
            return N((flags["bOverkill"] ?? 0) != 0)
        case "FamDefeatSealedOnCheer":
            return N((flags["bSealed"] ?? 0) != 0)
        case "AdvanceConditionMetOnWin":
            return N(final_win_next())
        case "FamRetreatOnWin":
            return N(G.level >= 3 && !G.challenge && (flags["bOverkill"] ?? 0) != 0)
        case "KeyItemSpitOnWin":
            return N(G.fragment && (G.keys & K_FRAGMENT) == 0)
        case "KeyItemsReturnOnWin":
            return N(G.level == 3 && G.level_wins == 2 && (G.keys_ever & (K_SILVER | K_GOLD)) != 0 && (G.keys & (K_SILVER | K_GOLD)) == 0)
        case "OneNightEnding":
            return N(G.one_nights + 1 >= 3)
        case "BarDrinkUsed":
            return N(G.bar_drink_used)
        case "ChallengeCanAdvance5":
            return N(challenge_can_skip(5))
        case "ChallengeCanAdvance10":
            return N(challenge_can_skip(10))
        case "ChallengeBGMLevel":
            return N(G.challenge ? (G.ch_l4 ? 4 : 0) : 0)
        case "TipAcquired":
            if p0 == "LustSoul" { return N(G.tip_lust) }
            if p0.hasPrefix("Memo") {
                let tail = String(p0.dropFirst(4))
                let idx = (Int(tail) ?? 0) / 10
                if idx < 0 || idx >= 30 { return N(0) }
                return N((G.memos >> idx) & 1)
            }
            return N(dgProgress.tips.contains(p0))
        case "FamTrickCutIn":
            return .string(cutInValue())
        default:
            break
        }

        if let x = args?.v[id] { return N(x) }

        // SearchValue (DGSearch.cpp:395-406). Flags marked true are host-provided scene state;
        // the remaining values read directly from G/state.
        switch id {
        case "HasEscapeSpecialSoul":
            var k = 0
            let n = min(soul_ids.count, G.soul_n.count)
            for s in 0..<n where soul_ids[s].contains("UNIQUE_ICE") && G.soul_n[s] != 0 { k += 1 }
            return N(k >= 3)
        case "SoulEnduresRecall":
            return N((G.keys & K_FRAGMENT) != 0)
        case "CanResumeSearch":
            return N(1)
        case "SearchResumed":
            return N((flags["SearchResumed"] ?? 0) != 0)
        case "LoseSearch":
            return N(!G.search_win)
        case "RabbitHasMemo":
            return N((flags["RabbitHasMemo"] ?? 0) != 0)
        case "TripDeath":
            let threshold: Double = ((G.endings >> 5) & 1) != 0 ? 0.05 : 0.5
            return N(!autoMode && !G.search_win && G.last_p_alc - G.p_max >= 10 && Double(frand()) < threshold)
        default:
            // DGScript.cpp:271: an unknown word is a string value (e.g. "Bottle").
            return .string(id)
        }
    }

    private func valueKeyBit(_ key: String) -> Int {
        if key == "KEY_GOLD" { return K_GOLD }
        if key == "KEY_SILVER" { return K_SILVER }
        return K_FRAGMENT
    }

    /// `UDGDirector::CutIn` (DGMatch.cpp:44-49), used by `FamTrickCutIn`.
    private func cutInValue() -> String {
        func kind(_ r: Int) -> String {
            switch r {
            case 1, 2, 13, 14, 17, 19: return "Rule"
            case 3, 4, 6, 8, 11: return "Bottle"
            case 7, 9, 12, 15, 16: return "Card"
            default: return ""
            }
        }
        let r0 = G.rule.count > 0 ? G.rule[0] : 0
        let r1 = G.rule.count > 1 ? G.rule[1] : 0
        let a = kind(r0), b = kind(r1)
        if a.isEmpty && b.isEmpty { return "None" }
        if a.isEmpty || b.isEmpty { return a + b }
        func rank(_ s: String) -> Int { s == "Bottle" ? 0 : s == "Rule" ? 1 : 2 }
        return rank(a) <= rank(b) ? a + b : b + a
    }
}
