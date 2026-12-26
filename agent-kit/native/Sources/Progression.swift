import Foundation
import UIKit

// MARK: - G12: cross-match / meta progression (identity, difficulty preview, challenge gate, endings)
//
// Additive evidence-backed model for the original progression surfaces that live outside the match loop:
//   * UDGDifficulty::Ready / Choose / FirstFocus (DGMenus.cpp:458-477)
//   * UDGGauge::Init (DGMenus.cpp:428-434) + UDGProgress::LevelRow/MaxLevel/Stat/XPFor/LevelAt (DGUI.cpp:449-453)
//   * UDGTitle::Ready / Tick1 / Button_Challenge (DGMenus.cpp:144-177, 191)
//   * UDGUI::Play (DGUI.cpp:290-295), UDGUI::NewGame (DGUI.cpp:490-496)
//   * UDGDirector::NewChallenge / ChallengeWins (DGMatch.cpp:564, 577)
//   * DGScript AchieveEnding / AdvanceChallengeRounds (DGScript.cpp:769, 777)
//
// Data tables stay in Rules.swift (lv_xp, lv_xp_hard, lv_alc, lv_trick, lv_hand, lv_lp, MAX_PLEVEL),
// audited against Resources/data/Game/Gameplay/MainGame/DT_PlayerLevelStatus.json. No new rules are invented.

// MARK: Gauge (UDGGauge::Init)

struct ProgressionGaugeModel: Equatable {
    let currentXP: Int
    let nextXP: Int
    let level: Int
    let maxLevel: Int
    let percent: Double
}

/// UDGGauge::Init: Mx = MaxLevel (20 rows of DT_PlayerLevelStatus), N = min(max(L,1), Mx-1),
/// Base = XPFor(N, Diff), Next = XPFor(N+1, Diff) - Base, Have = clamp(XP - Base, 0, Next).
func progressionGauge(xp: Int, level: Int, diff: Int) -> ProgressionGaugeModel {
    let mx = MAX_PLEVEL
    let n = min(max(level, 1), mx - 1)
    let base = xp_for(n, diff)
    let next = xp_for(n + 1, diff) - base
    let have = max(0, min(xp - base, next))
    return ProgressionGaugeModel(currentXP: have, nextXP: next, level: level, maxLevel: mx,
                                 percent: next != 0 ? Double(have) / Double(next) : 1.0)
}

// MARK: Difficulty preview (UDGDifficulty::Choose)

struct ProgressionDifficultyPreview: Equatable {
    let difficulty: Int
    let level: Int
    let alcoholMax: Int
    let trickCount: Int
    let handLimit: Int
    let lp: Int
    let gauge: ProgressionGaugeModel
}

/// UDGDifficulty::Choose(D): L = LevelAt(Progress->TotalXP, D); gauge Init(TotalXP, L, D);
/// AlcoholMax / LP / InitialHandCount (TrickCount) / HandLimit from UDGProgress::Stat(Column, L).
/// Stat reads DT_PlayerLevelStatus row L (lv_alc/lv_trick/lv_hand/lv_lp in Rules.swift).
func progressionDifficultyPreview(xp: Int, diff: Int) -> ProgressionDifficultyPreview {
    let d = diff != 0 ? 1 : 0
    let lv = level_at(xp, d)
    return ProgressionDifficultyPreview(difficulty: d, level: lv,
                                        alcoholMax: lv_alc[lv], trickCount: lv_trick[lv],
                                        handLimit: lv_hand[lv], lp: lv_lp[lv],
                                        gauge: progressionGauge(xp: xp, level: lv, diff: d))
}

/// Focus target of UDGDifficulty::FirstFocus: Card_Hard when Sel, Card_Normal otherwise.
func progressionDifficultyFocusCard(_ diff: Int) -> String { diff != 0 ? "Card_Hard" : "Card_Normal" }

// MARK: Title challenge gate (UDGTitle::Ready / Button_Challenge)

func progressionChallengeUnlocked() -> Bool { dgProgress.challengeUnlocked }

func progressionChallengeSeen() -> Bool { dgProgress.challengeSeen }

/// Button_Challenge head: bChallengeSeen = true; U->Save(); (badge hidden by the caller).
func progressionMarkChallengeSeen() {
    dgProgress.challengeSeen = true
    progress_save()
}

/// UDGTitle::Ready: Show("ChallengeNewBadge", bChallengeUnlocked && !bChallengeSeen, HitTestInvisible).
func progressionChallengeBadgeVisible() -> Bool { dgProgress.challengeUnlocked && !dgProgress.challengeSeen }

/// UDGDirector::ChallengeWins: rounds won in the challenge that is under way, -1 without one.
func progressionChallengeWins() -> Int {
    guard let d = dgProgress.runChallenge,
          let st = try? JSONDecoder().decode(GameState.self, from: d) else { return -1 }
    return st.level_wins
}

/// Button_Challenge dialog label 0: FText::Format("{0} {1}", UI/SYS_05BTN_TTL_010,
/// FText::Format(UI/SYS_05BTN_TURN_010, Wins + 1)) ("Continue Round N").
func progressionChallengeContinueLabel(wins: Int) -> String {
    let head = uiT("SYS_05BTN_TTL_010")
    let round = TextDB.shared.format(uiT("SYS_05BTN_TURN_010"), ["\(wins + 1)"])
    return "\(head) \(round)"
}

/// Button_Challenge dialog label 1: UI/SYS_05BTN_TTL_000 ("New Game").
func progressionChallengeNewGameLabel() -> String { uiT("SYS_05BTN_TTL_000") }

/// Confirm-New-Game message: UI/SYS_05BTN_TTL_081.
func progressionChallengeOverwriteMessage() -> String { uiT("SYS_05BTN_TTL_081") }

/// Button_Challenge option 1 confirmed: Progress->RunChallenge.Reset() (DGMenus.cpp:174) + U->Save().
func progressionResetChallengeRun() {
    dgProgress.runChallenge = nil
    progress_save()
}

/// UDGUI::Play(bChallenge): on the title challenge path LoadRun(true) is tried first and
/// NewChallenge() runs when the slot is empty (DGUI.cpp:293; DGMatch.cpp:577).
func progressionPlayChallenge(load: () -> Bool, newChallenge: () -> Void) {
    if !load() {
        newChallenge()
    }
}

// MARK: Endings + challenge unlock (DGScript.cpp:769 AchieveEnding)

/// AchieveEnding(N): G.endings |= 1<<N; G.endings_run |= 1<<N; Progress->Endings.AddUnique(N);
/// if (N >= 10 && !bChallengeUnlocked) bChallengeUnlocked = true; Sync(); U->Save().
func progressionAchieveEnding(_ n: Int) {
    if n >= 0 && n < 31 {
        G.endings |= 1 << n
        G.endings_run |= 1 << n
    }
    if !dgProgress.endings.contains(n) { dgProgress.endings.append(n) }
    if n >= 10 && !dgProgress.challengeUnlocked { dgProgress.challengeUnlocked = true }
    sync_progress()
    progress_save()
}

/// G05 read-side helpers for the ending gallery / unlock checks (unlock storage itself lives in
/// progressionAchieveEnding above: dgProgress.endings in UserDefaults "dg.progress.v12").
func progressionHasEnding(_ n: Int) -> Bool { dgProgress.endings.contains(n) }

func progressionUnlockedEndings() -> [Int] { Array(Set(dgProgress.endings)).sorted() }

/// AdvanceChallengeRounds(Count): challenge_skip(Count); Sync() (DGScript.cpp:777).
func progressionAdvanceChallengeRounds(_ count: Int) {
    challenge_skip(count)
    sync_progress()
}

// MARK: Difficulty Help tutorial (UDGDifficulty::Ready DGMenus.cpp:465)

/// UDGDifficulty gauge HelpButton opens the UDGUI::Tutorial dialog with Help/HELP_060_TITLE + HELP_060_TEXT.
func progressionDifficultyHelpTitle() -> String { TextDB.shared.text(table: "Help", key: "HELP_060_TITLE") }
func progressionDifficultyHelpBody() -> String { TextDB.shared.text(table: "Help", key: "HELP_060_TEXT") }
