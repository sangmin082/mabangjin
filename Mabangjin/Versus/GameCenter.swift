import GameKit

/// Game Center 순위표와 업적. 로그인한 사용자에게만 보낸다.
/// 기록은 기기에 있는 것이 기준이고, Game Center에는 그때그때 지금 값을 다시 보낸다(높은 기록만 남는다).
@MainActor
enum GameCenter {
    static let starsBoard = "com.mabangjin.game.stars"
    static let stagesBoard = "com.mabangjin.game.stages"
    static let winsBoard = "com.mabangjin.game.wins"
    /// 매주 월요일에 새로 시작하는 순위표: 주간 챌린지 다섯 판 합계 시간(짧을수록 위)
    static let weeklyBoard = "com.mabangjin.game.weekly"

    struct Achievement {
        let id: String
        let target: Int
        let value: () -> Int
    }

    /// App Store Connect에 만든 업적과 같은 목록 (scripts/asc_gamecenter.py)
    static let achievements: [Achievement] = [
        Achievement(id: "com.mabangjin.game.ach.stage1", target: 1) { Levels.cleared },
        Achievement(id: "com.mabangjin.game.ach.stages10", target: 10) { Levels.cleared },
        Achievement(id: "com.mabangjin.game.ach.stages50", target: 50) { Levels.cleared },
        Achievement(id: "com.mabangjin.game.ach.stages100", target: 100) { Levels.cleared },
        Achievement(id: "com.mabangjin.game.ach.stages300", target: Levels.count) { Levels.cleared },
        Achievement(id: "com.mabangjin.game.ach.stars100", target: 100) { Levels.totalStars },
        Achievement(id: "com.mabangjin.game.ach.stars450", target: 450) { Levels.totalStars },
        Achievement(id: "com.mabangjin.game.ach.stars900", target: Levels.count * 3) { Levels.totalStars },
        Achievement(id: "com.mabangjin.game.ach.streak7", target: 7) { Stats.streak },
        Achievement(id: "com.mabangjin.game.ach.streak30", target: 30) { Stats.streak },
        Achievement(id: "com.mabangjin.game.ach.trial", target: 1) { Stats.trialPasses },
        Achievement(id: "com.mabangjin.game.ach.win1", target: 1) { VersusStats.wins },
        Achievement(id: "com.mabangjin.game.ach.win10", target: 10) { VersusStats.wins },
        Achievement(id: "com.mabangjin.game.ach.weekly1", target: 1) { Weekly.completedWeeks },
    ]

    static var available: Bool { GKLocalPlayer.local.isAuthenticated }

    /// 지금 기록을 순위표와 업적에 보낸다
    static func sync() {
        guard available else { return }
        let player = GKLocalPlayer.local
        let scores = [(Levels.totalStars, starsBoard), (Levels.cleared, stagesBoard), (VersusStats.wins, winsBoard)]
        // 전에 보낸 것보다 오른 업적만 보낸다 (완료 알림이 한 번만 뜨게)
        let defaults = UserDefaults.standard
        var raised: [GKAchievement] = []
        for item in achievements {
            let percent = min(100, Double(item.value()) * 100 / Double(item.target))
            let key = "gc.reported.\(item.id)"
            guard percent > defaults.double(forKey: key) else { continue }
            let achievement = GKAchievement(identifier: item.id)
            achievement.percentComplete = percent
            achievement.showsCompletionBanner = true
            raised.append(achievement)
        }
        Task {
            for (score, board) in scores where score > 0 {
                try? await GKLeaderboard.submitScore(score, context: 0, player: player, leaderboardIDs: [board])
            }
            guard !raised.isEmpty else { return }
            do {
                try await GKAchievement.report(raised)
                for achievement in raised {
                    defaults.set(achievement.percentComplete, forKey: "gc.reported.\(achievement.identifier)")
                }
            } catch {
                // 다음 기회에 다시 보낸다
            }
        }
    }

    /// 주간 챌린지 합계 시간(초)을 이번 주 순위표에 보낸다
    static func submitWeekly(seconds: Int) {
        guard available, seconds > 0 else { return }
        Task {
            try? await GKLeaderboard.submitScore(seconds, context: 0, player: GKLocalPlayer.local,
                                                 leaderboardIDs: [weeklyBoard])
        }
    }

    /// 이번 주 순위표를 연다
    static func showWeekly() {
        guard available else {
            VersusSession.shared.signIn()
            return
        }
        if #available(iOS 18.0, *) {
            GKAccessPoint.shared.trigger(leaderboardID: weeklyBoard, playerScope: .global, timeScope: .week) {}
        } else {
            show(.leaderboards)
        }
    }

    /// 순위표나 업적 화면을 연다. 로그인이 안 되어 있으면 로그인부터
    static func show(_ state: GKGameCenterViewControllerState) {
        guard available else {
            VersusSession.shared.signIn()
            return
        }
        GKAccessPoint.shared.trigger(state: state) {}
    }
}
