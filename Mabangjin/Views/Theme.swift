import SwiftUI

/// 앱 전역 팔레트 — 밤빛 석판 위에 양피지 타일, 금빛 악센트.
/// 라이트/다크 분기 없이 하나의 톤으로 고정한다.
enum Theme {
    static let night = Color(red: 0.086, green: 0.098, blue: 0.137)      // 배경
    static let slate = Color(red: 0.149, green: 0.165, blue: 0.220)      // 판·카드
    static let slot = Color(red: 0.063, green: 0.071, blue: 0.102)       // 빈칸
    static let parchment = Color(red: 0.933, green: 0.890, blue: 0.784)  // 타일
    static let stone = Color(red: 0.600, green: 0.572, blue: 0.518)      // 처음부터 놓인 수
    static let ink = Color(red: 0.118, green: 0.110, blue: 0.133)        // 타일 위 글씨
    static let text = Color(red: 0.925, green: 0.910, blue: 0.867)       // 본문
    static let textSoft = Color(red: 0.925, green: 0.910, blue: 0.867).opacity(0.7)
    static let hairline = Color(red: 0.925, green: 0.910, blue: 0.867).opacity(0.16)
    static let gold = Color(red: 0.890, green: 0.682, blue: 0.290)       // 악센트: 선택·강조
    static let jade = Color(red: 0.353, green: 0.741, blue: 0.588)       // 합이 맞은 줄
    static let vermilion = Color(red: 0.898, green: 0.388, blue: 0.310)  // 합이 틀린 줄
}

/// 본문 버튼: 금빛 테두리의 플랫 버튼
struct GoldButtonStyle: ButtonStyle {
    var filled: Bool = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, weight: .semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .foregroundStyle(filled ? Theme.ink : Theme.gold)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(filled ? Theme.gold : Color.clear)
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.gold, lineWidth: 1.5))
            )
            .opacity(!isEnabled ? 0.3 : (configuration.isPressed ? 0.6 : 1))
    }
}

/// 엔진 타입의 화면 표기 (엔진은 UI·현지화와 분리되어 있음)
extension Difficulty {
    var label: LocalizedStringKey {
        switch self {
        case .easy: "쉬움"
        case .normal: "보통"
        case .hard: "어려움"
        }
    }
}

/// 초를 12:34 꼴로
func clock(_ seconds: Int) -> String {
    let s = max(0, seconds)
    return String(format: "%d:%02d", s / 60, s % 60)
}
