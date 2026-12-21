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

    func signIn() {
        guard !GKLocalPlayer.local.isAuthenticated else {
            phase = .ready
            return
        }
        phase = .signingIn
        GKLocalPlayer.local.authenticateHandler = { [weak self] controller, error in
            Task { @MainActor in
                guard let self else { return }
                if let controller {
                    Self.topController()?.present(controller, animated: true)
                } else if GKLocalPlayer.local.isAuthenticated {
                    self.phase = .ready
                } else {
                    self.phase = error == nil ? .signedOut : .unavailable
                }
            }
        }
    }

    // MARK: - 상대 찾기

    func findOpponent() {
        guard GKLocalPlayer.local.isAuthenticated else {
            signIn()
            return
        }
        let request = GKMatchRequest()
        request.minPlayers = 2
        request.maxPlayers = 2
        guard let controller = GKMatchmakerViewController(matchRequest: request) else { return }
        controller.matchmakerDelegate = self
        phase = .searching
        Self.topController()?.present(controller, animated: true)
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

/// 대전 판 위에 붙는 상대 진행 막대. 내 진행과 완성을 상대에게 알린다.
struct VersusBar: View {
    @ObservedObject var session: VersusSession
    @ObservedObject var model: GameModel

    var body: some View {
        let total = max(session.opponentTotal, model.blankCount, 1)
        HStack(spacing: 10) {
            Image(systemName: "person.fill")
                .font(.caption)
                .foregroundStyle(Theme.vermilion)
            Text(session.opponentName.isEmpty ? String(localized: "상대") : session.opponentName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.slot)
                    Capsule()
                        .fill(Theme.vermilion)
                        .frame(width: geo.size.width * CGFloat(session.opponentProgress) / CGFloat(total))
                }
            }
            .frame(height: 8)
            Text(verbatim: "\(session.opponentProgress)/\(total)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(Theme.textSoft)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .animation(.easeOut(duration: 0.3), value: session.opponentProgress)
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
            case .lost:
                // 거의 같이 끝나 승리가 패배로 바뀌면 승리 기록을 되돌린다
                if old == .won { VersusStats.undoWin() }
                VersusStats.record(won: false)
            default:
                break
            }
        }
    }
}

/// 대전 전적
enum VersusStats {
    static var wins: Int { UserDefaults.standard.integer(forKey: "versus.wins") }
    static var losses: Int { UserDefaults.standard.integer(forKey: "versus.losses") }

    static func undoWin() {
        UserDefaults.standard.set(max(0, wins - 1), forKey: "versus.wins")
    }

    static func record(won: Bool) {
        let key = won ? "versus.wins" : "versus.losses"
        UserDefaults.standard.set(UserDefaults.standard.integer(forKey: key) + 1, forKey: key)
    }
}
