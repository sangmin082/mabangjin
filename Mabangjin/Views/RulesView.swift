import SwiftUI

/// 규칙과 작성법 한 장
struct RulesView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showKey = false

    private let rules: [(title: LocalizedStringKey, body: LocalizedStringKey)] = [
        ("마방진", "1부터 칸 수만큼의 수를 한 번씩 써서 가로줄, 세로줄, 두 대각선의 합을 모두 같게 만듭니다."),
        ("타일 놓기", "타일을 누르고 칸을 누르면 놓입니다. 칸을 먼저 눌러도 됩니다. 놓인 타일은 눌러서 다른 칸으로 옮기고, 한 번 더 누르면 빠집니다."),
        ("합계 읽기", "판 오른쪽과 아래의 숫자는 그 줄이 목표까지 얼마나 남았는지입니다. 오른쪽 위와 아래 모서리는 두 대각선입니다. 줄이 맞으면 표시가 초록으로 바뀝니다."),
        ("퍼즐 풀기", "답이 하나뿐인 퍼즐입니다. 쉬움은 한 칸 남은 줄을 빼기만 해도 풀리고, 어려워질수록 남은 수를 따져 봐야 합니다."),
        ("자유 작성", "1만 놓인 빈 판입니다. 합만 맞으면 어떤 배치든 정답입니다."),
        ("최종 시험", "7×7 자유 작성을 고대 문자 타일로, 한 시간 안에 끝내야 합니다. 들어가는 순간 시간이 흐르고, 나가도 멈추지 않습니다. 합계는 맞았는지만 알려 줍니다."),
    ]

    private let methods: [(title: LocalizedStringKey, body: LocalizedStringKey)] = [
        ("홀수 판 (3×3, 5×5, 7×7)", "1을 맨 윗줄 가운데에 놓고, 오른쪽 위 칸으로 올라가며 다음 수를 놓습니다. 판을 벗어나면 반대편으로 넘어가고, 갈 칸에 이미 수가 있으면 바로 아래 칸에 놓습니다."),
        ("1이 다른 칸에 있을 때 (5×5, 7×7)", "1에서 시작해 오른쪽으로 두 칸, 아래로 한 칸씩 건너뛰며 다음 수를 놓습니다. 판을 벗어나면 반대편으로 넘어가고, 갈 칸에 이미 수가 있으면 왼쪽으로 한 칸 옮깁니다. 1이 어디에 있든 통합니다."),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ForEach(rules.indices, id: \.self) { i in
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Text(verbatim: "\(i + 1)")
                                .font(.system(size: 28, weight: .black, design: .serif))
                                .foregroundStyle(Theme.gold)
                                .frame(width: 24, alignment: .leading)
                            paragraph(rules[i].title, rules[i].body)
                        }
                    }

                    divider
                    Text("한 줄의 합")
                        .font(.system(.headline, design: .serif))
                    HStack(spacing: 0) {
                        ForEach(Array(Magic.sizes), id: \.self) { n in
                            VStack(spacing: 4) {
                                Text(verbatim: "\(n)×\(n)")
                                    .font(.caption)
                                    .foregroundStyle(Theme.textSoft)
                                Text(verbatim: "\(Magic.constant(n))")
                                    .font(.system(.title3, design: .rounded).weight(.bold))
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }

                    divider
                    Text("작성법")
                        .font(.system(.headline, design: .serif))
                    paragraph(methods[0].title, methods[0].body)
                    example(Constructor.siamese(5))
                    paragraph(methods[1].title, methods[1].body)
                    example(Constructor.knight(5, startRow: 1, startCol: 3))

                    divider
                    Text("고대 문자")
                        .font(.system(.headline, design: .serif))
                    Text("기호는 일곱 개뿐이고, 1부터 49까지를 기호 하나나 둘로 적습니다. 규칙을 스스로 찾아내는 것도 시험의 일부입니다.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                    if showKey {
                        glyphKey
                    } else {
                        Button("해독표 보기") { showKey = true }
                            .buttonStyle(GoldButtonStyle())
                            .accessibilityIdentifier("show-key")
                    }
                }
                .foregroundStyle(Theme.text)
                .padding(24)
            }
            .background(Theme.night.ignoresSafeArea())
            .navigationTitle(Text("규칙과 작성법"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
        .tint(Theme.gold)
        .preferredColorScheme(.dark)
    }

    private var divider: some View {
        Rectangle().fill(Theme.hairline).frame(height: 1)
    }

    private func paragraph(_ title: LocalizedStringKey, _ body: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(.headline, design: .serif))
            Text(body)
                .font(.subheadline)
                .foregroundStyle(Theme.textSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// 완성된 5×5 예시. 1~5를 금빛으로 칠해 놓는 순서가 보이게 한다.
    private func example(_ cells: [Int]) -> some View {
        VStack(spacing: 3) {
            ForEach(0..<5, id: \.self) { r in
                HStack(spacing: 3) {
                    ForEach(0..<5, id: \.self) { c in
                        let value = cells[r * 5 + c]
                        Text(verbatim: "\(value)")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 34, height: 34)
                            .background(RoundedRectangle(cornerRadius: 5).fill(value <= 5 ? Theme.gold : Theme.parchment))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    private var glyphKey: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("기호의 획 수가 곧 값입니다(1~7). 기호가 둘이면 앞의 기호는 7이 몇 번 들었는지입니다. 앞 기호 × 7 + 뒤 기호.")
                .font(.subheadline)
                .foregroundStyle(Theme.textSoft)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                ForEach(1...7, id: \.self) { value in
                    keyTile(value)
                }
            }
            HStack(spacing: 6) {
                ForEach([8, 14, 15, 30, 49], id: \.self) { value in
                    keyTile(value)
                }
            }
        }
        .accessibilityIdentifier("glyph-key")
    }

    private func keyTile(_ value: Int) -> some View {
        VStack(spacing: 4) {
            TileFace(value: value, glyphs: true, size: 40)
                .frame(width: 40, height: 40)
                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.parchment))
            Text(verbatim: "\(value)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(Theme.textSoft)
        }
    }
}
