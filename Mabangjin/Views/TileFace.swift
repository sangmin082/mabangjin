import SwiftUI

/// 고대 문자의 기호 하나(1...7). 세로 기둥에 획이 하나씩 늘어난다 — 획의 수가 곧 값이다.
struct GlyphShape: Shape {
    let digit: Int

    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }
        // 기둥, 오른쪽 위 가지, 왼쪽 위 가지, 오른쪽 아래 가지, 왼쪽 아래 가지, 윗막대, 아랫막대
        let strokes: [(CGPoint, CGPoint)] = [
            (point(0.5, 0.06), point(0.5, 0.94)),
            (point(0.5, 0.40), point(0.95, 0.20)),
            (point(0.5, 0.40), point(0.05, 0.20)),
            (point(0.5, 0.64), point(0.95, 0.84)),
            (point(0.5, 0.64), point(0.05, 0.84)),
            (point(0.2, 0.06), point(0.8, 0.06)),
            (point(0.2, 0.94), point(0.8, 0.94)),
        ]
        var path = Path()
        for stroke in strokes.prefix(max(1, min(digit, strokes.count))) {
            path.move(to: stroke.0)
            path.addLine(to: stroke.1)
        }
        return path
    }
}

/// 타일 위의 값: 숫자 또는 고대 문자
struct TileFace: View {
    let value: Int
    let glyphs: Bool
    let size: CGFloat
    var color: Color = Theme.ink

    var body: some View {
        if glyphs {
            let digits = Glyph.digits(value)
            HStack(spacing: size * 0.09) {
                ForEach(digits.indices, id: \.self) { i in
                    GlyphShape(digit: digits[i])
                        .stroke(color, style: StrokeStyle(lineWidth: max(1.5, size * 0.065), lineCap: .round))
                        .frame(width: size * 0.26, height: size * 0.54)
                }
            }
        } else {
            Text(verbatim: "\(value)")
                .font(.system(size: size * 0.44, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }
}
