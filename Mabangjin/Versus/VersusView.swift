import GameKit
import SwiftUI

/// 1:1 대전 대기 화면: Game Center 로그인, 상대 찾기, 전적
struct VersusView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var session = VersusSession.shared
    @State private var tick = 0

    var body: some View {
        ZStack {
            Theme.night.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(.body, weight: .semibold))
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(Text("나가기"))
                    .accessibilityIdentifier("back")
                    Spacer()
                }
                .foregroundStyle(Theme.gold)
                .padding(.horizontal, 4)

                VStack(alignment: .leading, spacing: 10) {
                    Text("1:1 대전")
                        .font(.system(size: 36, weight: .black, design: .serif))
                        .foregroundStyle(Theme.text)
                    Text("같은 4×4 퍼즐을 먼저 완성하는 사람이 이깁니다. 상대가 얼마나 채웠는지 위쪽 막대로 보입니다.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 26)
                .padding(.top, 12)

                record
                    .padding(.horizontal, 26)
                    .padding(.top, 28)

                Spacer()

                VStack(spacing: 12) {
                    statusText
                    actionButton
                }
                .padding(.horizontal, 26)
                .padding(.bottom, 32)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            tick += 1
            if session.phase == .signedOut { session.signIn() }
        }
        .fullScreenCover(item: $session.current, onDismiss: {
            session.finish()
            tick += 1
        }) { match in
            GameScreen(mode: match.mode, versus: session)
        }
    }

    private var record: some View {
        _ = tick
        return HStack(spacing: 28) {
            stat("\(VersusStats.wins)", "승")
            stat("\(VersusStats.losses)", "패")
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("versus-record")
    }

    private func stat(_ value: String, _ label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value)
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.gold)
            Text(label)
                .font(.caption)
                .foregroundStyle(Theme.textSoft)
        }
    }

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
            }
            .frame(maxWidth: .infinity)
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var actionButton: some View {
        switch session.phase {
        case .ready, .searching, .playing:
            Button {
                session.findOpponent()
            } label: {
                Label("상대 찾기", systemImage: "person.2.fill")
            }
            .buttonStyle(GoldButtonStyle(filled: true))
            .disabled(session.phase != .ready)
            .accessibilityIdentifier("versus-find")
        case .signingIn:
            ProgressView().tint(Theme.gold).frame(maxWidth: .infinity)
        case .signedOut, .unavailable:
            Button("Game Center 로그인") { session.signIn() }
                .buttonStyle(GoldButtonStyle())
                .accessibilityIdentifier("versus-login")
        }
    }
}
