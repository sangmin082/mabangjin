import GameKit
import SwiftUI

/// 1:1 대전 대기 화면: 맞대결 그림, 등급, 전적, 순위표, 상대 찾기
struct VersusView: View {
    @ObservedObject private var session = VersusSession.shared
    @State private var tick = 0

    var body: some View {
        ZStack {
            Theme.night.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("1:1 대전")
                            .font(.system(size: 30, weight: .black, design: .serif))
                            .foregroundStyle(Theme.text)
                        Text("같은 퍼즐을 먼저 완성하는 사람이 이깁니다")
                            .font(.system(.footnote, design: .serif))
                            .foregroundStyle(Theme.textSoft)
                    }
                    .padding(.top, 20)
                    .padding(.bottom, 4)
                    faceOff
                    tierCard
                    record
                    leaderboardButton
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 10) {
                    statusText
                    actionButton
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 12)
                .background(Theme.night.opacity(0.96))
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            tick += 1
            if ProcessInfo.processInfo.arguments.contains("-uiTestVersus") {
                session.showSignedInForScreenshot()
            } else if session.phase == .signedOut {
                session.signIn()
            }
        }
        .fullScreenCover(item: $session.current, onDismiss: {
            session.finish()
            tick += 1
        }) { match in
            GameScreen(mode: match.mode, versus: session)
        }
    }

    // MARK: - 맞대결 그림

    private var myName: String {
        GKLocalPlayer.local.isAuthenticated ? GKLocalPlayer.local.displayName : ""
    }

    private var faceOff: some View {
        VStack(spacing: 16) {
            HStack(alignment: .center, spacing: 0) {
                PlayerBadge(initial: myName.isEmpty ? String(localized: "나") : String(myName.prefix(1)).uppercased(),
                            color: Theme.gold, searching: false)
                    .frame(maxWidth: .infinity)
                Text(verbatim: "VS")
                    .font(.system(size: 32, weight: .black, design: .serif))
                    .italic()
                    .foregroundStyle(LinearGradient(colors: [Theme.gold, Theme.vermilion], startPoint: .leading, endPoint: .trailing))
                    .shadow(color: Theme.gold.opacity(0.5), radius: 10)
                    .frame(width: 64)
                PlayerBadge(initial: "?", color: Theme.vermilion, searching: session.phase == .searching)
                    .frame(maxWidth: .infinity)
            }
            HStack(spacing: 0) {
                Group {
                    if myName.isEmpty { Text("나") } else { Text(verbatim: myName) }
                }
                .frame(maxWidth: .infinity)
                Color.clear.frame(width: 64, height: 1)
                Text(session.phase == .searching ? "찾는 중" : "상대")
                    .frame(maxWidth: .infinity)
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.text)
            .lineLimit(1)

            HStack(spacing: 8) {
                chip(Text(verbatim: "\(VersusSession.size)×\(VersusSession.size) ") + Text(VersusSession.difficulty.label))
                chip(Text("먼저 완성하면 승리"))
                chip(Text("진행 공개"))
            }
        }
        .padding(.vertical, 20)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(LinearGradient(colors: [Theme.slate, Theme.slate.opacity(0.7)], startPoint: .top, endPoint: .bottom))
        )
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Theme.gold.opacity(0.4), lineWidth: 1))
    }

    private func chip(_ text: Text) -> some View {
        text
            .font(.caption2.weight(.semibold))
            .foregroundStyle(Theme.textSoft)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(Theme.slot))
    }

    // MARK: - 등급

    private var tierCard: some View {
        _ = tick
        let tier = VersusStats.tier
        let wins = VersusStats.wins
        return HStack(spacing: 16) {
            RankMedal(tier: tier)
                .frame(width: 58, height: 58)
            VStack(alignment: .leading, spacing: 6) {
                Text(tier.name)
                    .font(.system(size: 19, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.text)
                if let next = tier.next {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.slot)
                            Capsule()
                                .fill(RankMedal.color(next))
                                .frame(width: geo.size.width * CGFloat(wins - tier.wins) / CGFloat(next.wins - tier.wins))
                        }
                    }
                    .frame(height: 8)
                    Text("다음 등급까지 \(next.wins - wins)승")
                        .font(.caption)
                        .foregroundStyle(Theme.textSoft)
                } else {
                    Text("가장 높은 등급입니다")
                        .font(.caption)
                        .foregroundStyle(Theme.textSoft)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(Theme.slate))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Theme.hairline, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("versus-tier")
    }

    // MARK: - 전적

    private var record: some View {
        _ = tick
        return HStack(spacing: 0) {
            stat("\(VersusStats.wins)", "승", Theme.gold)
            divider
            stat("\(VersusStats.losses)", "패", Theme.vermilion)
            divider
            stat(VersusStats.winRate.map { "\($0)%" } ?? "-", "승률", Theme.text)
            divider
            stat("\(VersusStats.bestStreak)", "최고 연승", Theme.text)
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 20).fill(Theme.slate))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Theme.hairline, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("versus-record")
    }

    private var divider: some View {
        Rectangle().fill(Theme.hairline).frame(width: 1, height: 36)
    }

    private func stat(_ value: String, _ label: LocalizedStringKey, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: value)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(color)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(label)
                .font(.caption2)
                .foregroundStyle(Theme.textSoft)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - 순위표

    private var leaderboardButton: some View {
        Button {
            GameCenter.show(.leaderboards)
        } label: {
            HStack(spacing: 14) {
                MenuArtView(icon: .trophy)
                    .frame(width: 30, height: 30)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(Theme.gold.opacity(0.13)))
                VStack(alignment: .leading, spacing: 2) {
                    Text("순위표")
                        .font(.system(size: 18, weight: .bold, design: .serif))
                        .foregroundStyle(Theme.text)
                    Text("대전 승수, 별, 단계 순위")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSoft)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.textSoft)
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 20).fill(Theme.slate))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Theme.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("versus-leaderboard")
    }

    // MARK: - 아래: 상태와 버튼

    @ViewBuilder
    private var statusText: some View {
        switch session.phase {
        case .unavailable:
            Text("Game Center에 로그인할 수 없습니다. 설정 앱의 Game Center에서 로그인한 뒤 다시 시도해 주세요")
                .font(.footnote)
                .foregroundStyle(Theme.vermilion)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        case .searching:
            HStack(spacing: 8) {
                ProgressView().tint(Theme.gold)
                Text("상대를 기다리는 중…")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSoft)
                if let started = session.searchStartedAt {
                    TimelineView(.periodic(from: started, by: 1)) { context in
                        let seconds = max(0, Int(context.date.timeIntervalSince(started)))
                        Text(verbatim: String(format: "%d:%02d", seconds / 60, seconds % 60))
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(Theme.gold)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var actionButton: some View {
        switch session.phase {
        case .ready, .playing:
            VStack(spacing: 10) {
                Button {
                    session.findOpponent()
                } label: {
                    HStack(spacing: 10) {
                        MenuArtView(icon: .tabVersus)
                            .frame(width: 24, height: 24)
                        Text("빠른 매칭")
                    }
                }
                .buttonStyle(GoldButtonStyle(filled: true))
                .disabled(session.phase != .ready)
                .accessibilityIdentifier("versus-find")
                Button {
                    session.inviteFriend()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "person.2.fill")
                        Text("친구 초대")
                    }
                }
                .buttonStyle(GoldButtonStyle())
                .disabled(session.phase != .ready)
                .accessibilityIdentifier("versus-invite")
            }
        case .searching:
            Button("취소") { session.cancelSearch() }
                .buttonStyle(GoldButtonStyle())
                .accessibilityIdentifier("versus-cancel")
        case .signingIn:
            ProgressView().tint(Theme.gold).frame(maxWidth: .infinity)
        case .signedOut, .unavailable:
            Button("Game Center 로그인") { session.signIn() }
                .buttonStyle(GoldButtonStyle())
                .accessibilityIdentifier("versus-login")
        }
    }
}

/// 둥근 선수 표: 머리글자와 색 테. 찾는 중이면 테가 퍼져 나간다
private struct PlayerBadge: View {
    let initial: String
    let color: Color
    let searching: Bool

    var body: some View {
        ZStack {
            if searching {
                Circle()
                    .stroke(color.opacity(0.5), lineWidth: 2)
                    .frame(width: 84, height: 84)
                    .phaseAnimator([false, true]) { view, phase in
                        view.scaleEffect(phase ? 1.25 : 0.95).opacity(phase ? 0 : 1)
                    } animation: { _ in .easeOut(duration: 1.2) }
            }
            Circle()
                .fill(RadialGradient(colors: [color.opacity(0.35), Theme.slot], center: .top, startRadius: 4, endRadius: 50))
                .frame(width: 76, height: 76)
                .overlay(Circle().strokeBorder(color, lineWidth: 3))
                .shadow(color: color.opacity(0.4), radius: 10)
            Text(verbatim: initial)
                .font(.system(size: 30, weight: .black, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.45)
                .padding(.horizontal, 8)
                .foregroundStyle(color)
        }
        .frame(height: 88)
    }
}

/// 등급 메달: 리본과 둥근 메달, 가운데 별
struct RankMedal: View {
    let tier: VersusStats.Tier

    static func color(_ tier: VersusStats.Tier) -> Color {
        switch tier {
        case .bronze: Color(red: 0.80, green: 0.52, blue: 0.32)
        case .silver: Color(red: 0.78, green: 0.80, blue: 0.85)
        case .gold: Theme.gold
        case .crystal: Color(red: 0.64, green: 0.52, blue: 0.95)
        }
    }

    var body: some View {
        let base = Self.color(tier)
        Canvas { c, size in
            let s = min(size.width, size.height)
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            func poly(_ points: [(CGFloat, CGFloat)]) -> Path {
                var path = Path()
                path.move(to: pt(points[0].0, points[0].1))
                for point in points.dropFirst() { path.addLine(to: pt(point.0, point.1)) }
                path.closeSubpath()
                return path
            }
            // 리본
            c.fill(poly([(0.22, 0.02), (0.42, 0.02), (0.58, 0.44), (0.38, 0.44)]), with: .color(Theme.vermilion))
            c.fill(poly([(0.58, 0.02), (0.78, 0.02), (0.62, 0.44), (0.42, 0.44)]), with: .color(Color(red: 0.70, green: 0.27, blue: 0.22)))
            // 메달
            let medal = Path(ellipseIn: CGRect(x: 0.16 * s, y: 0.34 * s, width: 0.68 * s, height: 0.64 * s))
            c.fill(medal, with: .color(base))
            c.fill(Path(ellipseIn: CGRect(x: 0.24 * s, y: 0.41 * s, width: 0.52 * s, height: 0.5 * s)), with: .color(Color.black.opacity(0.15)))
            c.fill(Path(ellipseIn: CGRect(x: 0.27 * s, y: 0.44 * s, width: 0.46 * s, height: 0.44 * s)), with: .color(base))
            // 별
            var star: [(CGFloat, CGFloat)] = []
            for k in 0..<10 {
                let angle = Double(k) * .pi / 5 - .pi / 2
                let r: CGFloat = k % 2 == 0 ? 0.16 : 0.07
                star.append((0.5 + r * CGFloat(cos(angle)), 0.66 + r * CGFloat(sin(angle))))
            }
            c.fill(poly(star), with: .color(Color.white.opacity(0.85)))
            // 반짝
            c.fill(Path(ellipseIn: CGRect(x: 0.26 * s, y: 0.42 * s, width: 0.14 * s, height: 0.08 * s)), with: .color(Color.white.opacity(0.45)))
        }
        .accessibilityHidden(true)
    }
}
