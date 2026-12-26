import UIKit

// MARK: - G06 meta screens + faithful save/continue
//
// Shared text/format helpers over Localization.swift's TextDB (`text(table:key:) -> String`; the
// duplicate legacy optional TextDB that used to live in Core.swift was removed), the save/continue
// hardening around Rules.swift's UDGProgress stand-in, and the lifecycle hook.

func g06T(_ table: String, _ key: String) -> String { TextDB.shared.text(table: table, key: key) }
func g06UI(_ key: String) -> String { g06T("UI", key) }
func g06Trick(_ key: String) -> String { g06T("Trick", key) }
func g06Item(_ key: String) -> String { g06T("Item", key) }
func g06Souls(_ key: String) -> String { g06T("SoulsSkill", key) }
func g06Help(_ key: String) -> String { g06T("Help", key) }

/// FText::Format for the single/multi `{0}`, `{1}` placeholders used by the UI tables.
func g06Fmt(_ fmt: String, _ args: [String]) -> String {
    var s = fmt
    for (i, a) in args.enumerated() { s = s.replacingOccurrences(of: "{\(i)}", with: a) }
    return s
}

/// UDGTrickList helpers (DGMenus.cpp 481-485): Known(I) for 1-based card index I, Seen(P, I).
func g06Known(_ i: Int) -> Int { card_known(i - 1) }
func g06Seen(_ i: Int) -> Int { max(dgProgress.seenRanks[i] ?? 0, i <= 3 ? 1 : 0) }
func g06KnownAll() -> Int {
    var n = 0
    for i in 1...10 { n += max(0, g06Known(i) + 1) }
    return n
}
func g06AnyNew() -> Bool {
    if g06KnownAll() <= (dgProgress.seenRanks[100] ?? 0) { return false }
    for i in 1...10 where g06Seen(i) < g06Known(i) + 1 { return true }
    return false
}

// MARK: - Save / continue runtime

/// True while a BattleView owns the stage (UDGDirector::Mode == Match/Search): SaveRun shows the
/// autosave toast and lifecycle persistence keeps the run snapshot intact (DGMatch.cpp 553-561).
var g06RunInProgress = false
/// Installed by an active BattleView so Rules.swift `save_run()` can raise WB_AutoSaveToast.
var g06ActiveSaveToast: ((Bool) -> Void)? = nil
private var g06SaveSystemInstalled = false

/// Called at the end of Rules.swift `save_run()`; UDGDirector::SaveRun toasts only in Match/Search.
func g06NotifySaveRun() {
    guard g06RunInProgress, let toast = g06ActiveSaveToast else { return }
    toast(false)
}

/// UDGDirector::LoadRun (DGMatch.cpp 562) + resume-point classification for UDGUI::Play(false).
enum G06ResumePoint {
    case match          // Run.where == 0: resume in the match (round start snapshot)
    case search         // Run.where == 1: original resumes the 3D search scene
    case none
}

func g06ClassifyResumePoint() -> G06ResumePoint {
    if G.where_ == 1 { return .search }
    if dgProgress.bStarted { return .match }
    return .none
}

/// G06 SaveSystem lifecycle registration (PlatformLifecycle.swift 56-66, 234).
/// The original has no app-level suspend save: autosaves happen only at UDGDirector::SaveRun
/// checkpoints. On suspend we therefore keep the last Run/RunChallenge snapshot exactly as saved
/// (so Continue resumes the round from its start) and only persist the already-synced progress
/// fields; nothing is written when no run is active or before progress_load().
func g06SaveSystemInstall() {
    guard !g06SaveSystemInstalled else { return }
    g06SaveSystemInstalled = true
    PlatformLifecycle.shared.registerSuspendHook(id: "g06.save") {
        guard g06RunInProgress else { return }
        sync_progress()
        progress_save()
        dgLog("G06 SaveSystem: suspend kept last SaveRun snapshot (run=\(dgProgress.run?.count ?? 0)B challenge=\(dgProgress.runChallenge?.count ?? 0)B started=\(dgProgress.bStarted ? 1 : 0))\n")
    }
    PlatformLifecycle.shared.registerResumeHook(id: "g06.save") {
        guard g06RunInProgress else { return }
        dgLog("G06 SaveSystem: resume in-place (last SaveRun snapshot untouched)\n")
    }
    dgLog("G06 SaveSystem: installed suspend/resume hooks id=g06.save key=\(dgProgressKey)\n")
}

/// Dump of the persisted profile for logs / verification (no secrets: local game save only).
func g06SaveSummaryLine() -> String {
    let runLen = dgProgress.run?.count ?? 0
    let chLen = dgProgress.runChallenge?.count ?? 0
    return "started=\(dgProgress.bStarted ? 1 : 0) diff=\(dgProgress.difficulty) level=\(dgProgress.level) totalXP=\(dgProgress.totalXP) coins=\(dgProgress.coins) gameLevel=\(dgProgress.gameLevel) round=\(dgProgress.round) challengeUnlocked=\(dgProgress.challengeUnlocked ? 1 : 0) challengeSeen=\(dgProgress.challengeSeen ? 1 : 0) seenRanks=\(dgProgress.seenRanks.count) tips=\(dgProgress.tips.count) readTips=\(dgProgress.readTips.count) souls=\(dgProgress.souls.count) endings=\(dgProgress.endings) run=\(runLen)B runChallenge=\(chLen)B"
}

/// Title/Continue diagnostics: prints the decoded run's resume point (Flow.continueRun).
func g06LogResume(_ tag: String) {
    dgLog("G06 Resume \(tag): point=\(g06ClassifyResumePoint()) where=\(G.where_) level=\(G.level) round=\(G.round) challenge=\(G.challenge ? 1 : 0) p_level=\(G.p_level) lives=\(G.lives) coins=\(G.coins) handLimit=\(G.hand_limit) save={\(g06SaveSummaryLine())}\n")
}
