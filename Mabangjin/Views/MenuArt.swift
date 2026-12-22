import SwiftUI

/// 메뉴 카드에 쓰는 손으로 그린 아이콘들. 지도 그림과 같은 방식(그림자, 어두운 면, 밝은 면)으로 그린다.
enum MenuIcon {
    case daily, puzzle, free, trial, rules, removeAds
}

/// 금빛 원 안에 그린 메뉴 아이콘
struct MenuIconView: View {
    let icon: MenuIcon
    var size: CGFloat = 46

    var body: some View {
        ZStack {
            Circle().fill(Theme.gold.opacity(0.13))
            Canvas { context, canvas in
                MenuArt.draw(icon, in: &context, s: min(canvas.width, canvas.height))
            }
            .frame(width: size * 0.72, height: size * 0.72)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private enum MenuArt {
    static let paper = Theme.parchment
    static let paperShade = Color(red: 0.80, green: 0.75, blue: 0.63)
    static let gold = Theme.gold
    static let goldDark = Color(red: 0.72, green: 0.52, blue: 0.20)
    static let goldLight = Color(red: 0.98, green: 0.85, blue: 0.52)
    static let red = Theme.vermilion
    static let redDark = Color(red: 0.70, green: 0.27, blue: 0.22)
    static let wood = Color(red: 0.55, green: 0.36, blue: 0.22)
    static let woodDark = Color(red: 0.40, green: 0.25, blue: 0.16)
    static let ink = Theme.ink
    static let shadow = Color.black.opacity(0.28)

    static func draw(_ icon: MenuIcon, in c: inout GraphicsContext, s: CGFloat) {
        switch icon {
        case .daily: daily(&c, s)
        case .puzzle: puzzle(&c, s)
        case .free: free(&c, s)
        case .trial: trial(&c, s)
        case .rules: rules(&c, s)
        case .removeAds: gem(&c, s)
        }
    }

    // MARK: 도우미

    private static func p(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }

    private static func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ s: CGFloat) -> Path {
        Path(roundedRect: CGRect(x: x * s, y: y * s, width: w * s, height: h * s), cornerRadius: r * s)
    }

    private static func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ s: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: (x - r) * s, y: (y - r) * s, width: 2 * r * s, height: 2 * r * s))
    }

    private static func poly(_ points: [(CGFloat, CGFloat)], _ s: CGFloat) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: p(first.0, first.1, s))
        for point in points.dropFirst() { path.addLine(to: p(point.0, point.1, s)) }
        path.closeSubpath()
        return path
    }

    // MARK: 오늘의 퍼즐: 한 장씩 넘기는 달력, 오늘 날짜

    private static func daily(_ c: inout GraphicsContext, _ s: CGFloat) {
        c.fill(rect(0.1, 0.16, 0.84, 0.8, 0.12, s), with: .color(shadow))
        c.fill(rect(0.06, 0.12, 0.84, 0.8, 0.12, s), with: .color(paperShade))
        c.fill(rect(0.06, 0.12, 0.84, 0.74, 0.12, s), with: .color(paper))
        // 빨간 머리띠
        c.fill(rect(0.06, 0.12, 0.84, 0.24, 0.12, s), with: .color(red))
        c.fill(Path(CGRect(x: 0.06 * s, y: 0.26 * s, width: 0.84 * s, height: 0.1 * s)), with: .color(red))
        c.fill(Path(CGRect(x: 0.06 * s, y: 0.32 * s, width: 0.84 * s, height: 0.04 * s)), with: .color(redDark))
        // 고리 두 개
        for x in [0.3, 0.66] as [CGFloat] {
            c.fill(rect(x - 0.045, 0.04, 0.09, 0.18, 0.045, s), with: .color(woodDark))
            c.fill(rect(x - 0.025, 0.05, 0.05, 0.12, 0.025, s), with: .color(goldLight))
        }
        // 오늘 날짜
        let day = Calendar.current.component(.day, from: Date())
        let number = c.resolve(Text(verbatim: "\(day)")
            .font(.system(size: s * 0.4, weight: .black, design: .rounded))
            .foregroundStyle(ink))
        c.draw(number, at: p(0.48, 0.62, s), anchor: .center)
    }

    // MARK: 퍼즐 풀기: 낙서 3×3 마방진 타일

    private static func puzzle(_ c: inout GraphicsContext, _ s: CGFloat) {
        let cell: CGFloat = 0.28
        let gap: CGFloat = 0.04
        let start: CGFloat = (1 - (cell * 3 + gap * 2)) / 2
        for row in 0..<3 {
            for col in 0..<3 {
                let x = start + CGFloat(col) * (cell + gap)
                let y = start + CGFloat(row) * (cell + gap)
                let center = row == 1 && col == 1
                c.fill(rect(x + 0.015, y + 0.025, cell, cell, 0.06, s), with: .color(shadow))
                c.fill(rect(x, y, cell, cell, 0.06, s), with: .color(center ? goldDark : paperShade))
                c.fill(rect(x, y, cell, cell - 0.04, 0.06, s), with: .color(center ? gold : paper))
                if center {
                    c.fill(circle(x + cell * 0.5, y + cell * 0.44, 0.06, s), with: .color(goldLight))
                } else {
                    c.fill(circle(x + cell * 0.5, y + cell * 0.44, 0.035, s), with: .color(ink.opacity(0.55)))
                }
            }
        }
    }

    // MARK: 자유 작성: 빈 종이 위의 연필

    private static func free(_ c: inout GraphicsContext, _ s: CGFloat) {
        // 종이
        c.fill(rect(0.1, 0.12, 0.62, 0.78, 0.06, s), with: .color(shadow))
        c.fill(rect(0.06, 0.08, 0.62, 0.78, 0.06, s), with: .color(paper))
        for y in [0.28, 0.42, 0.56] as [CGFloat] {
            c.fill(rect(0.14, y, 0.4, 0.035, 0.017, s), with: .color(paperShade))
        }
        c.fill(rect(0.14, 0.7, 0.22, 0.035, 0.017, s), with: .color(paperShade))
        // 연필: 오른쪽 위에서 왼쪽 아래로
        var pencil = c
        pencil.translateBy(x: 0.62 * s, y: 0.56 * s)
        pencil.rotate(by: .degrees(40))
        // 몸통은 (0,0)을 중심으로 세로로 그린다
        let w: CGFloat = 0.17
        pencil.fill(rect(-w / 2, -0.46, w, 0.1, 0.04, s), with: .color(Color(red: 0.95, green: 0.62, blue: 0.68)))
        pencil.fill(Path(CGRect(x: -w / 2 * s, y: -0.37 * s, width: w * s, height: 0.07 * s)), with: .color(Color(red: 0.78, green: 0.78, blue: 0.82)))
        pencil.fill(Path(CGRect(x: -w / 2 * s, y: -0.3 * s, width: w * s, height: 0.5 * s)), with: .color(gold))
        pencil.fill(Path(CGRect(x: 0.02 * s, y: -0.3 * s, width: (w / 2 - 0.02) * s, height: 0.5 * s)), with: .color(goldDark))
        pencil.fill(Path(CGRect(x: -w / 2 * s, y: -0.3 * s, width: 0.035 * s, height: 0.5 * s)), with: .color(goldLight))
        pencil.fill(poly([(-w / 2, 0.2), (w / 2, 0.2), (0, 0.38)], s), with: .color(Color(red: 0.93, green: 0.80, blue: 0.62)))
        pencil.fill(poly([(-0.03, 0.31), (0.03, 0.31), (0, 0.38)], s), with: .color(ink))
    }

    // MARK: 최종 시험: 나무 테 모래시계

    private static func trial(_ c: inout GraphicsContext, _ s: CGFloat) {
        let glass = Color(red: 0.78, green: 0.86, blue: 0.92).opacity(0.35)
        // 유리
        var bulbs = Path()
        bulbs.move(to: p(0.26, 0.16, s))
        bulbs.addLine(to: p(0.74, 0.16, s))
        bulbs.addQuadCurve(to: p(0.54, 0.5, s), control: p(0.74, 0.38, s))
        bulbs.addQuadCurve(to: p(0.74, 0.84, s), control: p(0.74, 0.62, s))
        bulbs.addLine(to: p(0.26, 0.84, s))
        bulbs.addQuadCurve(to: p(0.46, 0.5, s), control: p(0.26, 0.62, s))
        bulbs.addQuadCurve(to: p(0.26, 0.16, s), control: p(0.26, 0.38, s))
        c.fill(bulbs, with: .color(glass))
        // 모래: 위는 조금, 아래는 수북
        c.fill(poly([(0.36, 0.34), (0.64, 0.34), (0.5, 0.48)], s), with: .color(gold))
        c.fill(Path(CGRect(x: 0.49 * s, y: 0.48 * s, width: 0.02 * s, height: 0.26 * s)), with: .color(gold))
        var pile = Path()
        pile.move(to: p(0.3, 0.84, s))
        pile.addQuadCurve(to: p(0.7, 0.84, s), control: p(0.5, 0.6, s))
        pile.closeSubpath()
        c.fill(pile, with: .color(gold))
        c.fill(poly([(0.5, 0.71), (0.7, 0.84), (0.5, 0.84)], s), with: .color(goldDark))
        c.stroke(bulbs, with: .color(Color.white.opacity(0.55)), lineWidth: max(1, s * 0.03))
        // 나무 테와 기둥
        for x in [0.16, 0.8] as [CGFloat] {
            c.fill(rect(x, 0.14, 0.05, 0.72, 0.02, s), with: .color(woodDark))
        }
        for y in [0.06, 0.84] as [CGFloat] {
            c.fill(rect(0.1, y, 0.8, 0.1, 0.04, s), with: .color(wood))
            c.fill(rect(0.1, y + 0.06, 0.8, 0.04, 0.02, s), with: .color(woodDark))
        }
    }

    // MARK: 규칙과 작성법: 펼친 책

    private static func rules(_ c: inout GraphicsContext, _ s: CGFloat) {
        // 표지
        c.fill(poly([(0.04, 0.24), (0.5, 0.3), (0.96, 0.24), (0.96, 0.86), (0.5, 0.92), (0.04, 0.86)], s), with: .color(redDark))
        // 왼쪽, 오른쪽 쪽
        c.fill(poly([(0.08, 0.18), (0.5, 0.26), (0.5, 0.86), (0.08, 0.8)], s), with: .color(paper))
        c.fill(poly([(0.5, 0.26), (0.92, 0.18), (0.92, 0.8), (0.5, 0.86)], s), with: .color(paperShade))
        // 글줄
        for i in 0..<4 {
            let y = 0.34 + CGFloat(i) * 0.11
            var left = Path()
            left.move(to: p(0.16, y, s))
            left.addLine(to: p(0.42, y + 0.04, s))
            var right = Path()
            right.move(to: p(0.58, y + 0.04, s))
            right.addLine(to: p(i == 3 ? 0.72 : 0.84, y + (i == 3 ? 0.02 : 0), s))
            c.stroke(left, with: .color(ink.opacity(0.35)), style: StrokeStyle(lineWidth: max(1, s * 0.03), lineCap: .round))
            c.stroke(right, with: .color(ink.opacity(0.3)), style: StrokeStyle(lineWidth: max(1, s * 0.03), lineCap: .round))
        }
        // 책갈피
        c.fill(poly([(0.66, 0.2), (0.74, 0.19), (0.74, 0.42), (0.7, 0.37), (0.66, 0.43)], s), with: .color(gold))
        var spine = Path()
        spine.move(to: p(0.5, 0.26, s))
        spine.addLine(to: p(0.5, 0.86, s))
        c.stroke(spine, with: .color(Color.black.opacity(0.25)), lineWidth: max(1, s * 0.02))
    }

    // MARK: 광고 제거: 빛나는 보석

    private static func gem(_ c: inout GraphicsContext, _ s: CGFloat) {
        let top: CGFloat = 0.24
        let girdle: CGFloat = 0.42
        c.fill(poly([(0.12, girdle), (0.3, top), (0.7, top), (0.88, girdle), (0.5, 0.92)], s), with: .color(gold))
        c.fill(poly([(0.3, top), (0.7, top), (0.6, girdle), (0.4, girdle)], s), with: .color(goldLight))
        c.fill(poly([(0.12, girdle), (0.3, top), (0.4, girdle)], s), with: .color(goldLight.opacity(0.75)))
        c.fill(poly([(0.6, girdle), (0.7, top), (0.88, girdle)], s), with: .color(goldDark))
        c.fill(poly([(0.4, girdle), (0.6, girdle), (0.5, 0.92)], s), with: .color(gold))
        c.fill(poly([(0.6, girdle), (0.88, girdle), (0.5, 0.92)], s), with: .color(goldDark))
        c.fill(poly([(0.12, girdle), (0.4, girdle), (0.5, 0.92)], s), with: .color(Color(red: 0.93, green: 0.74, blue: 0.36)))
        sparkle(&c, s, x: 0.86, y: 0.14, r: 0.12)
        sparkle(&c, s, x: 0.12, y: 0.16, r: 0.07)
    }

    private static func sparkle(_ c: inout GraphicsContext, _ s: CGFloat, x: CGFloat, y: CGFloat, r: CGFloat) {
        let i = r * 0.28
        c.fill(poly([(x, y - r), (x + i, y - i), (x + r, y), (x + i, y + i), (x, y + r), (x - i, y + i), (x - r, y), (x - i, y - i)], s),
               with: .color(Color.white.opacity(0.9)))
    }
}
