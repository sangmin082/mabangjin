import SwiftUI

/// 오늘의 퍼즐, 주간 챌린지 결과를 이미지로 만들어 공유한다.
/// 판은 처음부터 놓인 칸(양피지)과 내가 채운 칸(금빛) 모양만 보여 주어 답이 드러나지 않는다.
struct ShareCard: Equatable {
    enum Kind: Equatable {
        case daily(day: Int)
        case weekly(week: Int)
    }

    let kind: Kind
    let seconds: Int
    let hints: Int?
    let givens: [Bool]
    let n: Int
    let streak: Int?

    static let appURL = URL(string: "https://apps.apple.com/app/id6845352781")!

    /// 오늘의 퍼즐 번호: 2026년 12월 1일이 1번
    static func dailyNumber(_ day: Int) -> Int {
        let calendar = Calendar(identifier: .gregorian)
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1)) ?? Date()
        let date = calendar.date(from: DateComponents(year: day / 10_000, month: day / 100 % 100, day: day % 100)) ?? Date()
        return max(1, (calendar.dateComponents([.day], from: start, to: date).day ?? 0) + 1)
    }

    var heading: Text {
        switch kind {
        case let .daily(day): Text("오늘의 퍼즐") + Text(verbatim: " #\(ShareCard.dailyNumber(day))")
        case let .weekly(week): Text("주간 챌린지") + Text(verbatim: " \(week / 100)-W\(week % 100)")
        }
    }

    /// 이미지와 함께 보내는 글
    var message: String {
        switch kind {
        case let .daily(day):
            String(localized: "마방진 오늘의 퍼즐 #\(ShareCard.dailyNumber(day)): \(clock(seconds))")
        case .weekly:
            String(localized: "마방진 주간 챌린지 다섯 판: \(clock(seconds))")
        }
    }
}

/// 공유 이미지 (가로 360pt, 3배로 그린다)
struct ShareCardView: View {
    let card: ShareCard

    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 10) {
                MiniSquare(cell: 11)
                Text("마방진")
                    .font(.system(size: 26, weight: .black, design: .serif))
                    .foregroundStyle(Theme.text)
                Spacer()
                card.heading
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.gold)
            }
            grid
            HStack(spacing: 0) {
                figure(Text(verbatim: clock(card.seconds)), Text(card.hints == nil ? "합계 시간" : "걸린 시간"))
                if let hints = card.hints {
                    figure(Text(verbatim: "\(hints)"), Text("힌트"))
                }
                if let streak = card.streak, streak > 0 {
                    figure(Text(verbatim: "\(streak)"), Text("연속"))
                }
            }
            Text("가로, 세로, 대각선의 합을 모두 같게")
                .font(.system(size: 12, design: .serif))
                .italic()
                .foregroundStyle(Theme.textSoft)
        }
        .padding(24)
        .frame(width: 360)
        .background(
            LinearGradient(colors: [Theme.slate, Theme.night], startPoint: .top, endPoint: .bottom)
        )
        .overlay(RoundedRectangle(cornerRadius: 0).strokeBorder(Theme.gold.opacity(0.5), lineWidth: 2))
    }

    private var grid: some View {
        let side: CGFloat = 220
        let gap: CGFloat = 4
        let cell = (side - gap * CGFloat(card.n - 1)) / CGFloat(card.n)
        return VStack(spacing: gap) {
            ForEach(0..<card.n, id: \.self) { row in
                HStack(spacing: gap) {
                    ForEach(0..<card.n, id: \.self) { column in
                        let given = card.givens[row * card.n + column]
                        RoundedRectangle(cornerRadius: cell * 0.18)
                            .fill(given ? Theme.parchment : Theme.gold)
                            .frame(width: cell, height: cell)
                            .overlay(RoundedRectangle(cornerRadius: cell * 0.18).fill(.black.opacity(given ? 0 : 0.06)))
                    }
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.slot))
    }

    private func figure(_ value: Text, _ label: Text) -> some View {
        VStack(spacing: 2) {
            value
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.text)
            label
                .font(.caption)
                .foregroundStyle(Theme.textSoft)
        }
        .frame(maxWidth: .infinity)
    }
}

/// 결과 카드 안의 "결과 공유" 버튼: 이미지를 그려 공유 시트로 보낸다
struct ShareResultButton: View {
    let card: ShareCard
    @State private var image: Image?
    @Environment(\.locale) private var locale

    var body: some View {
        Group {
            if let image {
                ShareLink(item: image,
                          message: Text(verbatim: "\(card.message)\n\(ShareCard.appURL.absoluteString)"),
                          preview: SharePreview("마방진", image: image)) {
                    label
                }
            } else {
                label.opacity(0.4)
            }
        }
        .buttonStyle(GoldButtonStyle())
        .accessibilityIdentifier("share-result")
        .task(id: card) { render() }
    }

    private var label: some View {
        HStack(spacing: 8) {
            Image(systemName: "square.and.arrow.up")
            Text("결과 공유")
        }
    }

    @MainActor
    private func render() {
        let renderer = ImageRenderer(content: ShareCardView(card: card).environment(\.locale, locale))
        renderer.scale = 3
        if let ui = renderer.uiImage { image = Image(uiImage: ui) }
    }
}
