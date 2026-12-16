import SwiftUI
import UIKit

/// 앱 전역 디자인 — 인쇄된 퍼즐 책.
/// 한지 빛 종이 위에 먹으로 찍힌 수, 사용자가 쓴 수는 펜(남색), 표식은 인주(붉은 도장).
/// 밝은 모드와 어두운 모드를 모두 지원한다.
enum Theme {
    // MARK: 색

    /// 바탕 종이
    static let paper = dynamic(light: 0xF3EEE4, dark: 0x161513)
    /// 카드·판 안쪽: 바탕보다 한 톤 밝은 종이
    static let sheet = dynamic(light: 0xFBF8F2, dark: 0x201E1B)
    /// 먹: 본문과 인쇄된 수
    static let ink = dynamic(light: 0x1E1C19, dark: 0xEDE7DB)
    /// 흐린 먹: 보조 글
    static let inkSoft = dynamic(light: 0x1E1C19, dark: 0xEDE7DB, alpha: 0.56)
    /// 아주 흐린 먹: 보조 표식
    static let inkFaint = dynamic(light: 0x1E1C19, dark: 0xEDE7DB, alpha: 0.32)
    /// 괘선
    static let rule = dynamic(light: 0x1E1C19, dark: 0xEDE7DB, alpha: 0.13)
    /// 굵은 괘선(판 테두리)
    static let ruleStrong = dynamic(light: 0x1E1C19, dark: 0xEDE7DB, alpha: 0.85)
    /// 인주: 로고, 강조, 틀린 줄
    static let seal = dynamic(light: 0xB83A2A, dark: 0xE2644F)
    /// 펜: 사용자가 놓은 수와 선택
    static let pen = dynamic(light: 0x24427E, dark: 0x9DB8EC)
    /// 펜 자국: 선택한 칸의 옅은 바탕
    static let penWash = dynamic(light: 0x24427E, dark: 0x9DB8EC, alpha: 0.12)
    /// 맞은 줄
    static let correct = dynamic(light: 0x2F6E4E, dark: 0x82C6A0)

    private static func dynamic(light: UInt32, dark: UInt32, alpha: CGFloat = 1) -> Color {
        Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255,
                           alpha: alpha)
        })
    }

    // MARK: 글꼴

    /// 수: 인쇄체 느낌의 세리프, 자릿수 폭 고정
    static func numeral(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .serif).monospacedDigit()
    }

    /// 화면 제목
    static let display = Font.system(size: 34, weight: .heavy)
    /// 단락 제목
    static let heading = Font.system(size: 19, weight: .bold)
    /// 작은 머리표 (섹션 이름)
    static let eyebrow = Font.system(size: 12, weight: .semibold)
}

/// 섹션 머리표: 작은 글자에 자간을 둔 흐린 먹
struct Eyebrow: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text)
            .font(Theme.eyebrow)
            .tracking(1.2)
            .foregroundStyle(Theme.inkSoft)
    }
}

/// 주 버튼: 먹을 칠한 직사각형
struct InkButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(Theme.paper)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.ink))
            .opacity(isEnabled ? (configuration.isPressed ? 0.78 : 1) : 0.3)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// 보조 버튼: 괘선 테두리
struct OutlineButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Theme.ruleStrong.opacity(0.5), lineWidth: 1)
            )
            .contentShape(Rectangle())
            .opacity(isEnabled ? (configuration.isPressed ? 0.6 : 1) : 0.3)
    }
}

/// 눌렀을 때 살짝 흐려지기만 하는 버튼 (목록 행 등)
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.55 : 1)
    }
}

/// 인주로 찍은 도장. 로고는 3×3 마방진, 결과 화면은 글자.
struct Seal<Content: View>: View {
    let size: CGFloat
    var filled = true
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            if filled {
                RoundedRectangle(cornerRadius: size * 0.1, style: .continuous)
                    .fill(Theme.seal)
            } else {
                RoundedRectangle(cornerRadius: size * 0.1, style: .continuous)
                    .strokeBorder(Theme.seal, lineWidth: max(2, size * 0.045))
                RoundedRectangle(cornerRadius: size * 0.06, style: .continuous)
                    .strokeBorder(Theme.seal, lineWidth: max(1, size * 0.015))
                    .padding(size * 0.08)
            }
            content
        }
        .frame(width: size, height: size)
    }
}

/// 로고: 도장 안에 3×3 마방진(낙서)
struct LogoSeal: View {
    var size: CGFloat = 56

    var body: some View {
        Seal(size: size) {
            let square = [4, 9, 2, 3, 5, 7, 8, 1, 6]
            VStack(spacing: 0) {
                ForEach(0..<3, id: \.self) { r in
                    HStack(spacing: 0) {
                        ForEach(0..<3, id: \.self) { c in
                            Text(verbatim: "\(square[r * 3 + c])")
                                .font(Theme.numeral(size * 0.22, weight: .semibold))
                                .foregroundStyle(Theme.paper)
                                .frame(width: size * 0.26, height: size * 0.26)
                        }
                    }
                }
            }
        }
        .accessibilityHidden(true)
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
