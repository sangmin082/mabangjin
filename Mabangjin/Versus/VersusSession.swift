import Foundation
import GameKit
import SwiftUI

/// 1:1 대전. Game Center로 상대를 찾고, 같은 seed로 같은 퍼즐을 만들어 먼저 완성하는 쪽이 이긴다.
/// 서버 없이 두 기기가 짧은 메시지만 주고받는다: 시작(seed), 진행 정도, 완성 시각, 기권.
@MainActor
final class VersusSession: NSObject, ObservableObject {
    static let shared = VersusSession()

    /// 대전 퍼즐: 1~2분 안에 끝나는 크기
    static let size = 4
    static let difficulty = Difficulty.normal

    enum Phase: Equatable {
        case signedOut
        case signingIn
        /// Game Center를 쓸 수 없음 (로그인 거부, 제한 등)
        case unavailable
        case ready
        case searching
        case playing
    }

    struct Match: Identifiable, Equatable {
        let seed: UInt64
        var id: UInt64 { seed }
        var mode: GameMode { .versus(seed: seed, n: VersusSession.size, difficulty: VersusSession.difficulty) }
    }

    @Published private(set) var phase: Phase = .signedOut
    /// 지금 하는 대전. 화면이 이 값으로 게임을 띄운다
    @Published var current: Match?
    @Published private(set) var opponentName = ""
    /// 상대가 정답 자리에 놓은 칸 / 채워야 할 칸
    @Published private(set) var opponentProgress = 0
    @Published private(set) var opponentTotal = 0
    @Published private(set) var opponentLeft = false

    /// 화면에 떠 있는 대전 판 (승패를 알린다)
    weak var model: GameModel?

    private var match: GKMatch?
    private var startedAt = Date()
    private var mySolveMillis: Int?
    /// 시작 메시지는 한 번만 보낸다
    private var begun = false

    // MARK: - 로그인

    /// 로그인 화면이 필요하지만 아직 보여 주지 않은 것 (앱을 켤 때 조용히 로그인하다 받은 것)
    private var pendingLogin: UIViewController?
    private var wantsLoginUI = false

    /// Game Center에 로그인한다. interactive가 false면 로그인 화면을 띄우지 않고 미뤄 둔다(앱을 켤 때).
    func signIn(interactive: Bool = true) {
        guard !GKLocalPlayer.local.isAuthenticated else {
            phase = .ready
            listenForInvites()
            GameCenter.sync()
            return
        }
        if interactive, let controller = pendingLogin {
            pendingLogin = nil
            phase = .signingIn
            Self.topController()?.present(controller, animated: true)
            return
        }
        wantsLoginUI = interactive
        phase = .signingIn
        GKLocalPlayer.local.authenticateHandler = { [weak self] controller, error in
            Task { @MainActor in
                guard let self else { return }
                if let controller {
                    if self.wantsLoginUI {
                        Self.topController()?.present(controller, animated: true)
                    } else {
                        self.pendingLogin = controller
                        self.phase = .signedOut
                    }
                } else if GKLocalPlayer.local.isAuthenticated {
                    self.phase = .ready
                    self.listenForInvites()
                    GameCenter.sync()
                } else {
                    self.phase = error == nil ? .signedOut : .unavailable
                }
            }
        }
    }

    /// 스토어 스크린샷용(-uiTestVersus): 로그인한 사용자가 보는 대기 화면
    func showSignedInForScreenshot() {
        phase = .ready
    }

    // MARK: - 상대 찾기

    /// 상대를 찾기 시작한 때 (대기 화면의 경과 시간)
    @Published private(set) var searchStartedAt: Date?

    private static func request() -> GKMatchRequest {
        let request = GKMatchRequest()
        request.minPlayers = 2
        request.maxPlayers = 2
        return request
    }

    /// 빠른 매칭: 애플 기본 창 없이 우리 화면에서 무작위 상대를 찾는다
    func findOpponent() {
        guard GKLocalPlayer.local.isAuthenticated else {
            signIn()
            return
        }
        guard phase == .ready else { return }
        phase = .searching
        searchStartedAt = Date()
        Task {
            do {
                let match = try await GKMatchmaker.shared().findMatch(for: Self.request())
                guard phase == .searching else {
                    match.disconnect()
                    return
                }
                searchStartedAt = nil
                matched(match)
            } catch {
                // 취소했거나 찾지 못함
                if phase == .searching { phase = .ready }
                searchStartedAt = nil
            }
        }
    }

    /// 상대 찾기를 그만둔다
    func cancelSearch() {
        GKMatchmaker.shared().cancel()
        searchStartedAt = nil
        if phase == .searching { phase = .ready }
    }

    /// 친구 초대: 초대 보내기는 애플 화면으로만 할 수 있어, 초대 화면으로 바로 연다
    func inviteFriend() {
        guard GKLocalPlayer.local.isAuthenticated else {
            signIn()
            return
        }
        guard phase == .ready, let controller = GKMatchmakerViewController(matchRequest: Self.request()) else { return }
        controller.matchmakingMode = .inviteOnly
        controller.matchmakerDelegate = self
        phase = .searching
        Self.topController()?.present(controller, animated: true)
    }

    /// 받은 초대를 열면 바로 그 대전에 들어간다
    fileprivate func accept(_ invite: GKInvite) {
        guard current == nil else { return }
        if phase == .searching { GKMatchmaker.shared().cancel() }
        phase = .searching
        searchStartedAt = Date()
        Task {
            do {
                let match = try await GKMatchmaker.shared().match(for: invite)
                searchStartedAt = nil
                matched(match)
            } catch {
                searchStartedAt = nil
                phase = .ready
            }
        }
    }

    private var listening = false

    /// 로그인한 뒤 초대를 받을 수 있게 한다
    private func listenForInvites() {
        guard !listening else { return }
        listening = true
        GKLocalPlayer.local.register(self)
    }

    private func matched(_ match: GKMatch) {
        self.match = match
        match.delegate = self
        opponentLeft = false
        opponentProgress = 0
        opponentTotal = 0
        mySolveMillis = nil
        begun = false
        opponentName = match.players.first?.displayName ?? ""
        if match.expectedPlayerCount == 0 { begin() }
    }

    /// 두 사람이 모두 연결되면 플레이어 ID가 앞서는 쪽이 seed를 정해 보낸다
    private func begin() {
        guard !begun, let match, let opponent = match.players.first else { return }
        begun = true
        opponentName = opponent.displayName
        if GKLocalPlayer.local.gamePlayerID < opponent.gamePlayerID {
            let seed = UInt64.random(in: 1...UInt64.max)
            send(Message(kind: .start, seed: seed))
            start(seed: seed)
        }
    }

    private func start(seed: UInt64) {
        startedAt = Date()
        phase = .playing
        current = Match(seed: seed)
    }

    // MARK: - 판에서 부른다

    func reportProgress(_ correct: Int, of total: Int) {
        send(Message(kind: .progress, value: correct, total: total), reliable: false)
    }

    /// 내가 완성했다
    func reportSolved() {
        let millis = Int(Date().timeIntervalSince(startedAt) * 1000)
        mySolveMillis = millis
        send(Message(kind: .solved, value: millis))
    }

    /// 대전 중에 나간다
    func resign() {
        send(Message(kind: .resign))
        finish()
    }

    /// 결과를 본 뒤 판을 닫을 때
    func finish() {
        match?.disconnect()
        match?.delegate = nil
        match = nil
        current = nil
        phase = GKLocalPlayer.local.isAuthenticated ? .ready : .signedOut
    }

    // MARK: - 메시지

    private struct Message: Codable {
        enum Kind: String, Codable { case start, progress, solved, resign }
        var kind: Kind
        var seed: UInt64?
        var value: Int?
        var total: Int?
    }

    private func send(_ message: Message, reliable: Bool = true) {
        guard let match, let data = try? JSONEncoder().encode(message) else { return }
        try? match.sendData(toAllPlayers: data, with: reliable ? .reliable : .unreliable)
    }

    private func received(_ message: Message) {
        switch message.kind {
        case .start:
            if let seed = message.seed, current == nil { start(seed: seed) }
        case .progress:
            opponentProgress = message.value ?? 0
            opponentTotal = message.total ?? 0
        case .solved:
            opponentProgress = opponentTotal
            let theirs = message.value ?? 0
            // 거의 같이 끝났으면 더 빨리 끝낸 쪽이 이긴다
            if let mine = mySolveMillis, mine <= theirs { return }
            model?.endVersus(won: false)
        case .resign:
            opponentGone()
        }
    }

    private func opponentGone() {
        // 승부가 난 뒤에 연결이 끊긴 것은 기권이 아니다
        guard model?.isPlaying == true else { return }
        opponentLeft = true
        model?.endVersus(won: true)
    }

    // MARK: - 화면 맨 위의 컨트롤러

    static func topController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var top = scene?.keyWindow?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}

extension VersusSession: GKMatchmakerViewControllerDelegate {
    nonisolated func matchmakerViewControllerWasCancelled(_ viewController: GKMatchmakerViewController) {
        Task { @MainActor in
            viewController.dismiss(animated: true)
            self.phase = .ready
        }
    }

    nonisolated func matchmakerViewController(_ viewController: GKMatchmakerViewController, didFailWithError error: Error) {
        Task { @MainActor in
            viewController.dismiss(animated: true)
            self.phase = .ready
        }
    }

    nonisolated func matchmakerViewController(_ viewController: GKMatchmakerViewController, didFind match: GKMatch) {
        Task { @MainActor in
            viewController.dismiss(animated: true)
            self.matched(match)
        }
    }
}

extension VersusSession: GKLocalPlayerListener {
    nonisolated func player(_ player: GKPlayer, didAccept invite: GKInvite) {
        Task { @MainActor in self.accept(invite) }
    }
}

extension VersusSession: GKMatchDelegate {
    nonisolated func match(_ match: GKMatch, didReceive data: Data, fromRemotePlayer player: GKPlayer) {
        guard let message = try? JSONDecoder().decode(Message.self, from: data) else { return }
        Task { @MainActor in self.received(message) }
    }

    nonisolated func match(_ match: GKMatch, player: GKPlayer, didChange state: GKPlayerConnectionState) {
        Task { @MainActor in
            switch state {
            case .connected:
                if match.expectedPlayerCount == 0, self.current == nil { self.begin() }
            case .disconnected:
                self.opponentGone()
            default:
                break
            }
        }
    }
}

/// 대전 판 위에 붙는 진행 막대: 나와 상대가 정답 자리에 놓은 칸. 내 진행과 완성을 상대에게 알린다.
struct VersusBar: View {
    @ObservedObject var session: VersusSession
    @ObservedObject var model: GameModel

    var body: some View {
        let total = max(session.opponentTotal, model.blankCount, 1)
        VStack(spacing: 6) {
            row(name: Text("나"), initial: "나", color: Theme.gold, value: model.correctCount, total: total)
            row(name: session.opponentName.isEmpty ? Text("상대") : Text(verbatim: session.opponentName),
                initial: String(session.opponentName.prefix(1)).uppercased(), color: Theme.vermilion,
                value: session.opponentProgress, total: total)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.slate))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.hairline, lineWidth: 1))
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
        .animation(.easeOut(duration: 0.3), value: session.opponentProgress)
        .animation(.easeOut(duration: 0.3), value: model.correctCount)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("opponent")
        .onAppear {
            session.model = model
            session.reportProgress(model.correctCount, of: model.blankCount)
        }
        .onChange(of: model.correctCount) { _, value in
            session.reportProgress(value, of: model.blankCount)
        }
        .onChange(of: model.outcome) { old, outcome in
            switch outcome {
            case .won:
                if !session.opponentLeft { session.reportSolved() }
                VersusStats.record(won: true)
                GameCenter.sync()
            case .lost:
                // 거의 같이 끝나 승리가 패배로 바뀌면 승리 기록을 되돌린다
                if old == .won { VersusStats.undoWin() }
                VersusStats.record(won: false)
            default:
                break
            }
        }
    }

    private func row(name: Text, initial: String, color: Color, value: Int, total: Int) -> some View {
        HStack(spacing: 10) {
            Text(verbatim: initial.isEmpty ? "?" : initial)
                .font(.system(size: 12, weight: .black, design: .rounded))
                .foregroundStyle(Theme.ink)
                .frame(width: 24, height: 24)
                .background(Circle().fill(color))
            name
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .frame(width: 70, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.slot)
                    Capsule()
                        .fill(LinearGradient(colors: [color.opacity(0.7), color], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(8, geo.size.width * CGFloat(min(value, total)) / CGFloat(total)))
                }
            }
            .frame(height: 10)
            Text(verbatim: "\(value)/\(total)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(Theme.textSoft)
                .frame(width: 40, alignment: .trailing)
        }
    }
}

/// 대전 전적과 등급
enum VersusStats {
    private static var defaults: UserDefaults { .standard }

    static var wins: Int { defaults.integer(forKey: "versus.wins") }
    static var losses: Int { defaults.integer(forKey: "versus.losses") }
    /// 지금 이어지는 연승
    static var streak: Int { defaults.integer(forKey: "versus.streak") }
    static var bestStreak: Int { defaults.integer(forKey: "versus.bestStreak") }

    /// 승률(%). 한 판도 안 했으면 nil
    static var winRate: Int? {
        let games = wins + losses
        return games > 0 ? Int((Double(wins) * 100 / Double(games)).rounded()) : nil
    }

    static func undoWin() {
        defaults.set(max(0, wins - 1), forKey: "versus.wins")
        defaults.set(max(0, streak - 1), forKey: "versus.streak")
    }

    static func record(won: Bool) {
        let key = won ? "versus.wins" : "versus.losses"
        defaults.set(defaults.integer(forKey: key) + 1, forKey: key)
        let next = won ? streak + 1 : 0
        defaults.set(next, forKey: "versus.streak")
        if next > bestStreak { defaults.set(next, forKey: "versus.bestStreak") }
    }

    /// 승수로 오르는 등급
    enum Tier: Int, CaseIterable {
        case bronze, silver, gold, crystal

        /// 이 등급이 되는 승수
        var wins: Int { [0, 5, 15, 30][rawValue] }

        var name: LocalizedStringKey {
            switch self {
            case .bronze: "청동 등급"
            case .silver: "은 등급"
            case .gold: "금 등급"
            case .crystal: "수정 등급"
            }
        }

        var next: Tier? { Tier(rawValue: rawValue + 1) }
    }

    static var tier: Tier {
        Tier.allCases.last { wins >= $0.wins } ?? .bronze
    }
}
