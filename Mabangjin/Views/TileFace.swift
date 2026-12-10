import SwiftUI

/// 타일 위의 숫자
struct TileFace: View {
    let value: Int
    let size: CGFloat
    var color: Color = Theme.ink

    var body: some View {
        Text(verbatim: "\(value)")
            .font(.system(size: size * 0.44, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}
