import SwiftUI

/// 규칙과 작성법 한 장
struct RulesView: View {
    @Environment(\.dismiss) private var dismiss

    private let rules: [(title: LocalizedStringKey, body: LocalizedStringKey)] = [
        ("마방진", "1부터 칸 수만큼의 수를 한 번씩 써서 가로줄, 세로줄, 두 대각선의 합을 모두 같게 만듭니다."),
        ("타일 놓기", "타일을 누르고 칸을 누르면 놓입니다. 칸을 먼저 눌러도 됩니다. 놓인 타일은 눌러서 다른 칸으로 옮기고, 한 번 더 누르면 빠집니다."),
        ("합계 읽기", "판 오른쪽과 아래의 숫자는 그 줄이 목표까지 얼마나 남았는지입니다. 오른쪽 위와 아래 모서리는 두 대각선입니다. 줄이 맞으면 표시가 초록으로 바뀝니다."),
        ("퍼즐 풀기", "답이 하나뿐인 퍼즐입니다. 쉬움은 한 칸 남은 줄을 빼기만 해도 풀리고, 어려워질수록 남은 수를 따져 봐야 합니다."),
        ("자유 작성", "1만 놓인 빈 판입니다. 합만 맞으면 어떤 배치든 정답입니다."),
        ("최종 시험", "7×7 자유 작성을 한 시간 안에 끝내야 합니다. 들어가는 순간 시간이 흐르고, 나가도 멈추지 않습니다. 합계는 맞았는지만 알려 줍니다."),
    ]

    private let methods: [(title: LocalizedStringKey, body: LocalizedStringKey)] = [
        ("홀수 판 (3×3, 5×5, 7×7)", "1을 맨 윗줄 가운데에 놓고, 오른쪽 위 칸으로 올라가며 다음 수를 놓습니다. 판을 벗어나면 반대편으로 넘어가고, 갈 칸에 이미 수가 있으면 바로 아래 칸에 놓습니다."),
        ("1이 다른 칸에 있을 때 (5×5, 7×7)", "1에서 시작해 오른쪽으로 두 칸, 아래로 한 칸씩 건너뛰며 다음 수를 놓습니다. 판을 벗어나면 반대편으로 넘어가고, 갈 칸에 이미 수가 있으면 왼쪽으로 한 칸 옮깁니다. 1이 어디에 있든 통합니다."),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(rules.indices, id: \.self) { i in
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Text(verbatim: String(format: "%02d", i + 1))
                                .font(Theme.numeral(13, weight: .semibold))
                                .foregroundStyle(Theme.seal)
                                .frame(width: 22, alignment: .leading)
                            paragraph(rules[i].title, rules[i].body)
                        }
                        .padding(.bottom, 22)
                    }

                    sectionTitle("한 줄의 합")
                    HStack(spacing: 0) {
                        ForEach(Array(Magic.sizes), id: \.self) { n in
                            VStack(spacing: 6) {
                                Text(verbatim: "\(n)×\(n)")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Theme.inkSoft)
                                Text(verbatim: "\(Magic.constant(n))")
                                    .font(Theme.numeral(22, weight: .semibold))
                                    .foregroundStyle(Theme.ink)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .overlay(alignment: .leading) {
                                if n != Magic.sizes.lowerBound {
                                    Rectangle().fill(Theme.rule).frame(width: 1)
                                }
                            }
                        }
                    }
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.sheet))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.rule, lineWidth: 1))
                    .padding(.bottom, 32)

                    sectionTitle("작성법")
                    paragraph(methods[0].title, methods[0].body)
                    example(Constructor.siamese(5))
                        .padding(.vertical, 20)
                    paragraph(methods[1].title, methods[1].body)
                    example(Constructor.knight(5, startRow: 1, startCol: 3))
                        .padding(.top, 20)
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 40)
            }
            .background(Theme.paper.ignoresSafeArea())
            .navigationTitle(Text("규칙과 작성법"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.paper, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .tint(Theme.ink)
    }

    private func sectionTitle(_ text: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Rectangle().fill(Theme.rule).frame(height: 1)
            Text(text)
                .font(Theme.heading)
                .foregroundStyle(Theme.ink)
        }
        .padding(.top, 6)
        .padding(.bottom, 14)
    }

    private func paragraph(_ title: LocalizedStringKey, _ body: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Text(body)
                .font(.system(size: 15))
                .lineSpacing(3)
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// 완성된 5×5 예시. 퍼즐 책 그림처럼 괘선 판에 1~5만 인주색으로 찍어 놓는 순서가 보이게 한다.
    private func example(_ cells: [Int]) -> some View {
        let unit: CGFloat = 40
        let grid = unit * 5
        return ZStack(alignment: .topLeading) {
            Rectangle().fill(Theme.sheet)
            ForEach(0..<25, id: \.self) { i in
                let value = cells[i]
                Text(verbatim: "\(value)")
                    .font(Theme.numeral(16, weight: value <= 5 ? .bold : .regular))
                    .foregroundStyle(value <= 5 ? Theme.seal : Theme.ink.opacity(0.7))
                    .frame(width: unit, height: unit)
                    .offset(x: CGFloat(i % 5) * unit, y: CGFloat(i / 5) * unit)
            }
            Path { path in
                for k in 1..<5 {
                    let p = CGFloat(k) * unit
                    path.move(to: CGPoint(x: p, y: 0)); path.addLine(to: CGPoint(x: p, y: grid))
                    path.move(to: CGPoint(x: 0, y: p)); path.addLine(to: CGPoint(x: grid, y: p))
                }
            }
            .stroke(Theme.rule, lineWidth: 1)
            Rectangle().strokeBorder(Theme.ruleStrong, lineWidth: 1.5)
        }
        .frame(width: grid, height: grid)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }
}
