import SwiftUI

/// 스테이지 지도 길가에 놓는 손으로 그린 소품들.
/// 모두 한 변이 s인 정사각형 안에 그리고, 바닥이 아래쪽이다.
enum Prop: CaseIterable {
    case oak, pine, bush, flowers, grass, mushroom
    case reeds, pond, rock
    case cactus, dune, mesa, boulder
    case deadTree
    case snowPine, snowRock
    case volcano, lavaRock
    case island, cloud, birds
    case column, brokenColumn, arch
    case crystal, crystals
    case star, moon
    case tower, pennant
    case cottage, crown, padlock, fog

    /// 소품이 차지하는 크기 배율 (나무는 크게, 풀은 작게)
    var scale: CGFloat {
        switch self {
        case .grass, .flowers, .birds, .star: 0.6
        case .mushroom, .rock, .lavaRock, .snowRock, .bush: 0.75
        case .tower, .volcano, .mesa, .island: 1.25
        default: 1
        }
    }
}

/// 소품 하나를 그린다
struct PropView: View {
    let prop: Prop
    var flipped = false

    var body: some View {
        Canvas { context, size in
            PropArt.draw(prop, in: &context, s: min(size.width, size.height))
        }
        .scaleEffect(x: flipped ? -1 : 1, y: 1)
        .accessibilityHidden(true)
    }
}

// MARK: - 그리기

private enum Palette {
    static let bark = Color(red: 0.36, green: 0.25, blue: 0.18)
    static let barkDark = Color(red: 0.26, green: 0.18, blue: 0.13)
    static let leaf = Color(red: 0.24, green: 0.50, blue: 0.32)
    static let leafDark = Color(red: 0.16, green: 0.37, blue: 0.25)
    static let leafLight = Color(red: 0.42, green: 0.66, blue: 0.40)
    static let pine = Color(red: 0.15, green: 0.40, blue: 0.31)
    static let pineDark = Color(red: 0.10, green: 0.29, blue: 0.23)
    static let stone = Color(red: 0.50, green: 0.51, blue: 0.56)
    static let stoneDark = Color(red: 0.36, green: 0.37, blue: 0.42)
    static let stoneLight = Color(red: 0.66, green: 0.67, blue: 0.71)
    static let water = Color(red: 0.24, green: 0.48, blue: 0.70)
    static let waterLight = Color(red: 0.46, green: 0.68, blue: 0.86)
    static let sand = Color(red: 0.86, green: 0.70, blue: 0.45)
    static let sandDark = Color(red: 0.72, green: 0.55, blue: 0.34)
    static let cactus = Color(red: 0.36, green: 0.58, blue: 0.38)
    static let cactusDark = Color(red: 0.25, green: 0.45, blue: 0.29)
    static let clay = Color(red: 0.78, green: 0.43, blue: 0.30)
    static let clayDark = Color(red: 0.60, green: 0.30, blue: 0.22)
    static let clayLight = Color(red: 0.88, green: 0.58, blue: 0.40)
    static let snow = Color(red: 0.93, green: 0.96, blue: 1.0)
    static let snowShade = Color(red: 0.72, green: 0.82, blue: 0.92)
    static let lava = Color(red: 0.98, green: 0.52, blue: 0.20)
    static let lavaHot = Color(red: 1.0, green: 0.80, blue: 0.35)
    static let basalt = Color(red: 0.24, green: 0.22, blue: 0.24)
    static let basaltLight = Color(red: 0.36, green: 0.32, blue: 0.33)
    static let cloud = Color(red: 0.88, green: 0.91, blue: 0.98)
    static let cloudShade = Color(red: 0.68, green: 0.74, blue: 0.88)
    static let marble = Color(red: 0.86, green: 0.81, blue: 0.70)
    static let marbleShade = Color(red: 0.66, green: 0.60, blue: 0.50)
    static let crystal = Color(red: 0.62, green: 0.48, blue: 0.92)
    static let crystalLight = Color(red: 0.82, green: 0.74, blue: 1.0)
    static let crystalDark = Color(red: 0.44, green: 0.32, blue: 0.74)
    static let starlight = Color(red: 1.0, green: 0.92, blue: 0.62)
    static let shadow = Color.black.opacity(0.22)
}

private enum PropArt {
    static func draw(_ prop: Prop, in c: inout GraphicsContext, s: CGFloat) {
        switch prop {
        case .oak: oak(&c, s)
        case .pine: pine(&c, s, snowy: false)
        case .bush: bush(&c, s)
        case .flowers: flowers(&c, s)
        case .grass: grass(&c, s)
        case .mushroom: mushroom(&c, s)
        case .reeds: reeds(&c, s)
        case .pond: pond(&c, s)
        case .rock: rock(&c, s, base: Palette.stone, dark: Palette.stoneDark, light: Palette.stoneLight)
        case .cactus: cactus(&c, s)
        case .dune: dune(&c, s)
        case .mesa: mesa(&c, s)
        case .boulder: rock(&c, s, base: Palette.clay, dark: Palette.clayDark, light: Palette.clayLight)
        case .deadTree: deadTree(&c, s)
        case .snowPine: pine(&c, s, snowy: true)
        case .snowRock: snowRock(&c, s)
        case .volcano: volcano(&c, s)
        case .lavaRock: lavaRock(&c, s)
        case .island: island(&c, s)
        case .cloud: cloud(&c, s)
        case .birds: birds(&c, s)
        case .column: column(&c, s, broken: false)
        case .brokenColumn: column(&c, s, broken: true)
        case .arch: arch(&c, s)
        case .crystal: crystal(&c, s, x: 0.5, height: 0.8, width: 0.26)
        case .crystals: crystals(&c, s)
        case .star: star(&c, s)
        case .moon: moon(&c, s)
        case .tower: tower(&c, s)
        case .pennant: pennant(&c, s)
        case .cottage: cottage(&c, s)
        case .crown: crown(&c, s)
        case .padlock: padlock(&c, s)
        case .fog: fog(&c, s)
        }
    }

    // MARK: 도우미

    private static func p(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }

    private static func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ s: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: (x - r) * s, y: (y - r) * s, width: 2 * r * s, height: 2 * r * s))
    }

    private static func ellipse(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ s: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: (x - rx) * s, y: (y - ry) * s, width: 2 * rx * s, height: 2 * ry * s))
    }

    private static func poly(_ points: [(CGFloat, CGFloat)], _ s: CGFloat) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: p(first.0, first.1, s))
        for point in points.dropFirst() { path.addLine(to: p(point.0, point.1, s)) }
        path.closeSubpath()
        return path
    }

    private static func groundShadow(_ c: inout GraphicsContext, _ s: CGFloat, width: CGFloat = 0.32) {
        c.fill(ellipse(0.5, 0.95, width, 0.05, s), with: .color(Palette.shadow))
    }

    // MARK: 숲과 들

    private static func oak(_ c: inout GraphicsContext, _ s: CGFloat) {
        groundShadow(&c, s)
        c.fill(poly([(0.45, 0.95), (0.47, 0.58), (0.53, 0.58), (0.55, 0.95)], s), with: .color(Palette.bark))
        c.fill(poly([(0.5, 0.95), (0.5, 0.6), (0.53, 0.58), (0.55, 0.95)], s), with: .color(Palette.barkDark))
        c.fill(circle(0.33, 0.52, 0.18, s), with: .color(Palette.leafDark))
        c.fill(circle(0.67, 0.5, 0.19, s), with: .color(Palette.leafDark))
        c.fill(circle(0.5, 0.36, 0.25, s), with: .color(Palette.leaf))
        c.fill(circle(0.34, 0.46, 0.15, s), with: .color(Palette.leaf))
        c.fill(circle(0.43, 0.28, 0.12, s), with: .color(Palette.leafLight.opacity(0.8)))
        c.fill(circle(0.6, 0.44, 0.05, s), with: .color(Palette.leafLight.opacity(0.5)))
    }

    private static func pine(_ c: inout GraphicsContext, _ s: CGFloat, snowy: Bool) {
        groundShadow(&c, s, width: 0.26)
        c.fill(poly([(0.46, 0.95), (0.46, 0.82), (0.54, 0.82), (0.54, 0.95)], s), with: .color(Palette.bark))
        let tiers: [(base: CGFloat, half: CGFloat, top: CGFloat)] = [(0.86, 0.34, 0.46), (0.66, 0.27, 0.28), (0.46, 0.2, 0.06)]
        for tier in tiers {
            c.fill(poly([(0.5 - tier.half, tier.base), (0.5, tier.top), (0.5 + tier.half, tier.base)], s), with: .color(Palette.pine))
            c.fill(poly([(0.5, tier.top), (0.5 + tier.half, tier.base), (0.5, tier.base)], s), with: .color(Palette.pineDark))
            if snowy {
                let cap = (tier.base - tier.top) * 0.38
                let capHalf = tier.half * 0.38
                c.fill(poly([(0.5 - capHalf, tier.top + cap), (0.5, tier.top), (0.5 + capHalf, tier.top + cap),
                             (0.5 + capHalf * 0.4, tier.top + cap * 0.8), (0.5, tier.top + cap * 1.1),
                             (0.5 - capHalf * 0.5, tier.top + cap * 0.85)], s),
                       with: .color(Palette.snow))
                c.fill(poly([(0.5 - tier.half, tier.base), (0.5 + tier.half, tier.base),
                             (0.5 + tier.half * 0.7, tier.base - 0.03), (0.5 - tier.half * 0.8, tier.base - 0.025)], s),
                       with: .color(Palette.snowShade))
            }
        }
    }

    private static func bush(_ c: inout GraphicsContext, _ s: CGFloat) {
        groundShadow(&c, s, width: 0.4)
        c.fill(circle(0.28, 0.72, 0.2, s), with: .color(Palette.leafDark))
        c.fill(circle(0.72, 0.72, 0.2, s), with: .color(Palette.leafDark))
        c.fill(circle(0.5, 0.62, 0.26, s), with: .color(Palette.leaf))
        c.fill(poly([(0.1, 0.78), (0.9, 0.78), (0.88, 0.92), (0.12, 0.92)], s), with: .color(Palette.leafDark))
        c.fill(circle(0.42, 0.54, 0.1, s), with: .color(Palette.leafLight.opacity(0.75)))
        c.fill(circle(0.66, 0.66, 0.035, s), with: .color(Color(red: 0.92, green: 0.36, blue: 0.40)))
        c.fill(circle(0.3, 0.7, 0.03, s), with: .color(Color(red: 0.92, green: 0.36, blue: 0.40)))
    }

    private static func flowers(_ c: inout GraphicsContext, _ s: CGFloat) {
        let blooms: [(CGFloat, CGFloat, Color)] = [
            (0.22, 0.55, Color(red: 0.96, green: 0.62, blue: 0.72)),
            (0.5, 0.38, Color(red: 0.99, green: 0.86, blue: 0.42)),
            (0.78, 0.58, Color(red: 0.95, green: 0.95, blue: 0.96)),
        ]
        for (x, y, color) in blooms {
            var stem = Path()
            stem.move(to: p(x, 0.95, s))
            stem.addQuadCurve(to: p(x, y, s), control: p(x + 0.06, (0.95 + y) / 2, s))
            c.stroke(stem, with: .color(Palette.leafDark), lineWidth: max(1, s * 0.035))
            for k in 0..<5 {
                let angle = Double(k) / 5 * 2 * .pi
                c.fill(circle(x + CGFloat(cos(angle)) * 0.07, y + CGFloat(sin(angle)) * 0.07, 0.06, s), with: .color(color))
            }
            c.fill(circle(x, y, 0.045, s), with: .color(Color(red: 0.96, green: 0.70, blue: 0.20)))
        }
        c.fill(ellipse(0.32, 0.86, 0.08, 0.035, s), with: .color(Palette.leaf))
        c.fill(ellipse(0.66, 0.84, 0.08, 0.035, s), with: .color(Palette.leaf))
    }

    private static func grass(_ c: inout GraphicsContext, _ s: CGFloat) {
        let blades: [(CGFloat, CGFloat, CGFloat)] = [(0.3, 0.45, -0.12), (0.42, 0.3, -0.04), (0.52, 0.22, 0.03), (0.62, 0.35, 0.1), (0.72, 0.5, 0.16)]
        for (x, top, lean) in blades {
            var blade = Path()
            blade.move(to: p(x - 0.04, 0.95, s))
            blade.addQuadCurve(to: p(x + lean, top, s), control: p(x - 0.02, (0.95 + top) / 2, s))
            blade.addQuadCurve(to: p(x + 0.04, 0.95, s), control: p(x + 0.03, (0.95 + top) / 2, s))
            blade.closeSubpath()
            c.fill(blade, with: .color(x < 0.5 ? Palette.leaf : Palette.leafLight))
        }
    }

    private static func mushroom(_ c: inout GraphicsContext, _ s: CGFloat) {
        groundShadow(&c, s, width: 0.24)
        c.fill(poly([(0.42, 0.95), (0.44, 0.55), (0.56, 0.55), (0.58, 0.95)], s), with: .color(Color(red: 0.94, green: 0.89, blue: 0.80)))
        c.fill(poly([(0.5, 0.95), (0.5, 0.56), (0.56, 0.55), (0.58, 0.95)], s), with: .color(Color(red: 0.80, green: 0.74, blue: 0.64)))
        var cap = Path()
        cap.move(to: p(0.16, 0.6, s))
        cap.addCurve(to: p(0.84, 0.6, s), control1: p(0.18, 0.12, s), control2: p(0.82, 0.12, s))
        cap.closeSubpath()
        c.fill(cap, with: .color(Color(red: 0.84, green: 0.27, blue: 0.24)))
        c.fill(ellipse(0.5, 0.6, 0.34, 0.04, s), with: .color(Color(red: 0.62, green: 0.18, blue: 0.18)))
        c.fill(circle(0.36, 0.42, 0.05, s), with: .color(.white.opacity(0.9)))
        c.fill(circle(0.58, 0.32, 0.06, s), with: .color(.white.opacity(0.9)))
        c.fill(circle(0.68, 0.48, 0.035, s), with: .color(.white.opacity(0.9)))
    }

    // MARK: 물가

    private static func reeds(_ c: inout GraphicsContext, _ s: CGFloat) {
        let stalks: [(CGFloat, CGFloat, CGFloat)] = [(0.3, 0.3, -0.05), (0.45, 0.18, 0.0), (0.58, 0.26, 0.04), (0.7, 0.4, 0.08)]
        for (x, top, lean) in stalks {
            var stalk = Path()
            stalk.move(to: p(x, 0.95, s))
            stalk.addQuadCurve(to: p(x + lean, top, s), control: p(x, (0.95 + top) / 2, s))
            c.stroke(stalk, with: .color(Palette.leafDark), lineWidth: max(1, s * 0.03))
            c.fill(Path(roundedRect: CGRect(x: (x + lean - 0.035) * s, y: (top + 0.04) * s, width: 0.07 * s, height: 0.18 * s),
                        cornerRadius: 0.035 * s),
                   with: .color(Palette.bark))
        }
        var leaf = Path()
        leaf.move(to: p(0.4, 0.95, s))
        leaf.addQuadCurve(to: p(0.12, 0.55, s), control: p(0.3, 0.7, s))
        leaf.addQuadCurve(to: p(0.46, 0.95, s), control: p(0.34, 0.68, s))
        c.fill(leaf, with: .color(Palette.leaf))
    }

    private static func pond(_ c: inout GraphicsContext, _ s: CGFloat) {
        c.fill(ellipse(0.5, 0.72, 0.46, 0.2, s), with: .color(Palette.leafDark.opacity(0.7)))
        c.fill(ellipse(0.5, 0.72, 0.42, 0.17, s), with: .color(Palette.water))
        c.fill(ellipse(0.42, 0.67, 0.2, 0.05, s), with: .color(Palette.waterLight.opacity(0.6)))
        var pad = Path(ellipseIn: CGRect(x: 0.56 * s, y: 0.72 * s, width: 0.18 * s, height: 0.08 * s))
        pad = pad.subtracting(poly([(0.65, 0.76), (0.76, 0.72), (0.76, 0.78)], s))
        c.fill(pad, with: .color(Palette.leafLight))
        c.fill(circle(0.62, 0.74, 0.03, s), with: .color(Color(red: 0.97, green: 0.72, blue: 0.80)))
    }

    private static func rock(_ c: inout GraphicsContext, _ s: CGFloat, base: Color, dark: Color, light: Color) {
        groundShadow(&c, s, width: 0.38)
        let outline: [(CGFloat, CGFloat)] = [(0.12, 0.94), (0.2, 0.62), (0.42, 0.48), (0.66, 0.52), (0.86, 0.7), (0.9, 0.94)]
        c.fill(poly(outline, s), with: .color(base))
        c.fill(poly([(0.42, 0.48), (0.66, 0.52), (0.86, 0.7), (0.9, 0.94), (0.58, 0.94), (0.56, 0.66)], s), with: .color(dark))
        c.fill(poly([(0.2, 0.62), (0.42, 0.48), (0.5, 0.56), (0.3, 0.66)], s), with: .color(light))
    }

    // MARK: 사막과 협곡

    private static func cactus(_ c: inout GraphicsContext, _ s: CGFloat) {
        groundShadow(&c, s, width: 0.22)
        func capsule(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
            Path(roundedRect: CGRect(x: x * s, y: y * s, width: w * s, height: h * s), cornerRadius: w * s / 2)
        }
        c.fill(capsule(0.18, 0.36, 0.14, 0.3), with: .color(Palette.cactus))
        c.fill(capsule(0.18, 0.56, 0.3, 0.12), with: .color(Palette.cactus))
        c.fill(capsule(0.68, 0.26, 0.14, 0.3), with: .color(Palette.cactusDark))
        c.fill(capsule(0.52, 0.46, 0.3, 0.12), with: .color(Palette.cactusDark))
        c.fill(capsule(0.38, 0.12, 0.24, 0.84), with: .color(Palette.cactus))
        c.fill(Path(roundedRect: CGRect(x: 0.5 * s, y: 0.12 * s, width: 0.12 * s, height: 0.84 * s), cornerRadius: 0.06 * s),
               with: .color(Palette.cactusDark))
        for x in [0.45, 0.56] as [CGFloat] {
            var rib = Path()
            rib.move(to: p(x, 0.2, s))
            rib.addLine(to: p(x, 0.9, s))
            c.stroke(rib, with: .color(Color.black.opacity(0.12)), lineWidth: max(0.5, s * 0.012))
        }
        c.fill(circle(0.5, 0.12, 0.05, s), with: .color(Color(red: 0.98, green: 0.56, blue: 0.66)))
    }

    private static func dune(_ c: inout GraphicsContext, _ s: CGFloat) {
        var back = Path()
        back.move(to: p(0.0, 0.95, s))
        back.addQuadCurve(to: p(0.62, 0.95, s), control: p(0.38, 0.38, s))
        c.fill(back, with: .color(Palette.sandDark))
        var front = Path()
        front.move(to: p(0.28, 0.95, s))
        front.addQuadCurve(to: p(1.0, 0.95, s), control: p(0.68, 0.5, s))
        c.fill(front, with: .color(Palette.sand))
        var ridge = Path()
        ridge.move(to: p(0.42, 0.86, s))
        ridge.addQuadCurve(to: p(0.86, 0.9, s), control: p(0.66, 0.66, s))
        c.stroke(ridge, with: .color(Color.white.opacity(0.25)), lineWidth: max(1, s * 0.02))
    }

    private static func mesa(_ c: inout GraphicsContext, _ s: CGFloat) {
        c.fill(poly([(0.04, 0.95), (0.18, 0.42), (0.26, 0.36), (0.7, 0.36), (0.8, 0.44), (0.96, 0.95)], s), with: .color(Palette.clay))
        c.fill(poly([(0.6, 0.36), (0.7, 0.36), (0.8, 0.44), (0.96, 0.95), (0.66, 0.95)], s), with: .color(Palette.clayDark))
        c.fill(poly([(0.18, 0.42), (0.26, 0.36), (0.7, 0.36), (0.66, 0.42)], s), with: .color(Palette.clayLight))
        for y in [0.58, 0.74] as [CGFloat] {
            var band = Path()
            band.move(to: p(0.12, y, s))
            band.addLine(to: p(0.88, y + 0.02, s))
            c.stroke(band, with: .color(Palette.clayDark.opacity(0.6)), lineWidth: max(1, s * 0.025))
        }
    }

    // MARK: 늪

    private static func deadTree(_ c: inout GraphicsContext, _ s: CGFloat) {
        groundShadow(&c, s, width: 0.24)
        let width = max(1.5, s * 0.05)
        var trunk = Path()
        trunk.move(to: p(0.48, 0.95, s))
        trunk.addQuadCurve(to: p(0.52, 0.3, s), control: p(0.44, 0.6, s))
        c.stroke(trunk, with: .color(Palette.barkDark), style: StrokeStyle(lineWidth: width * 1.6, lineCap: .round))
        let branches: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (0.5, 0.55, 0.24, 0.36), (0.51, 0.45, 0.78, 0.28), (0.52, 0.34, 0.36, 0.14), (0.66, 0.36, 0.8, 0.16), (0.32, 0.43, 0.18, 0.3),
        ]
        for (x1, y1, x2, y2) in branches {
            var branch = Path()
            branch.move(to: p(x1, y1, s))
            branch.addQuadCurve(to: p(x2, y2, s), control: p((x1 + x2) / 2, y1 - 0.02, s))
            c.stroke(branch, with: .color(Palette.barkDark), style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
        c.fill(ellipse(0.7, 0.34, 0.06, 0.12, s), with: .color(Palette.leafDark.opacity(0.7)))
    }

    // MARK: 설원

    private static func snowRock(_ c: inout GraphicsContext, _ s: CGFloat) {
        rock(&c, s, base: Palette.stoneDark, dark: Color(red: 0.26, green: 0.28, blue: 0.34), light: Palette.stone)
        c.fill(poly([(0.2, 0.62), (0.42, 0.48), (0.66, 0.52), (0.86, 0.7), (0.72, 0.66), (0.6, 0.62), (0.44, 0.64), (0.3, 0.7)], s),
               with: .color(Palette.snow))
        c.fill(ellipse(0.5, 0.95, 0.44, 0.05, s), with: .color(Palette.snowShade))
    }

    // MARK: 화산

    private static func volcano(_ c: inout GraphicsContext, _ s: CGFloat) {
        c.fill(circle(0.56, 0.16, 0.08, s), with: .color(Color.white.opacity(0.18)))
        c.fill(circle(0.66, 0.08, 0.06, s), with: .color(Color.white.opacity(0.12)))
        c.fill(poly([(0.04, 0.95), (0.38, 0.34), (0.62, 0.34), (0.96, 0.95)], s), with: .color(Palette.basalt))
        c.fill(poly([(0.54, 0.34), (0.62, 0.34), (0.96, 0.95), (0.62, 0.95)], s), with: .color(Color.black.opacity(0.25)))
        c.fill(poly([(0.38, 0.34), (0.62, 0.34), (0.58, 0.4), (0.42, 0.4)], s), with: .color(Palette.lavaHot))
        var drip = Path()
        drip.move(to: p(0.44, 0.38, s))
        drip.addQuadCurve(to: p(0.32, 0.74, s), control: p(0.42, 0.56, s))
        drip.move(to: p(0.55, 0.38, s))
        drip.addQuadCurve(to: p(0.62, 0.62, s), control: p(0.56, 0.5, s))
        c.stroke(drip, with: .color(Palette.lava), style: StrokeStyle(lineWidth: max(1.5, s * 0.05), lineCap: .round))
    }

    private static func lavaRock(_ c: inout GraphicsContext, _ s: CGFloat) {
        rock(&c, s, base: Palette.basalt, dark: Color.black.opacity(0.55), light: Palette.basaltLight)
        var crack = Path()
        crack.move(to: p(0.3, 0.9, s))
        crack.addLine(to: p(0.38, 0.74, s))
        crack.addLine(to: p(0.32, 0.64, s))
        crack.move(to: p(0.38, 0.74, s))
        crack.addLine(to: p(0.5, 0.68, s))
        c.stroke(crack, with: .color(Palette.lava), style: StrokeStyle(lineWidth: max(1, s * 0.03), lineCap: .round, lineJoin: .round))
    }

    // MARK: 구름 섬

    private static func cloud(_ c: inout GraphicsContext, _ s: CGFloat) {
        c.fill(ellipse(0.5, 0.7, 0.4, 0.12, s), with: .color(Palette.cloudShade))
        c.fill(circle(0.32, 0.58, 0.14, s), with: .color(Palette.cloud))
        c.fill(circle(0.52, 0.5, 0.19, s), with: .color(Palette.cloud))
        c.fill(circle(0.7, 0.6, 0.12, s), with: .color(Palette.cloud))
        c.fill(ellipse(0.5, 0.66, 0.36, 0.08, s), with: .color(Palette.cloud))
    }

    private static func island(_ c: inout GraphicsContext, _ s: CGFloat) {
        c.fill(poly([(0.12, 0.52), (0.88, 0.52), (0.6, 0.86), (0.5, 0.98), (0.4, 0.84)], s), with: .color(Palette.bark))
        c.fill(poly([(0.5, 0.52), (0.88, 0.52), (0.6, 0.86), (0.5, 0.98)], s), with: .color(Palette.barkDark))
        c.fill(ellipse(0.5, 0.52, 0.39, 0.06, s), with: .color(Palette.leaf))
        c.fill(poly([(0.62, 0.5), (0.64, 0.32), (0.67, 0.32), (0.69, 0.5)], s), with: .color(Palette.bark))
        c.fill(circle(0.66, 0.28, 0.1, s), with: .color(Palette.leaf))
        c.fill(circle(0.63, 0.25, 0.05, s), with: .color(Palette.leafLight))
        c.fill(circle(0.3, 0.46, 0.05, s), with: .color(Palette.leafLight))
        c.fill(ellipse(0.22, 0.58, 0.12, 0.04, s), with: .color(Palette.cloud.opacity(0.8)))
        c.fill(ellipse(0.8, 0.62, 0.1, 0.035, s), with: .color(Palette.cloud.opacity(0.7)))
    }

    private static func birds(_ c: inout GraphicsContext, _ s: CGFloat) {
        for (x, y, w) in [(0.3, 0.4, 0.16), (0.62, 0.28, 0.12), (0.7, 0.55, 0.1)] as [(CGFloat, CGFloat, CGFloat)] {
            var bird = Path()
            bird.move(to: p(x - w, y - w * 0.3, s))
            bird.addQuadCurve(to: p(x, y, s), control: p(x - w * 0.5, y - w * 0.7, s))
            bird.addQuadCurve(to: p(x + w, y - w * 0.3, s), control: p(x + w * 0.5, y - w * 0.7, s))
            c.stroke(bird, with: .color(Palette.cloud.opacity(0.85)), style: StrokeStyle(lineWidth: max(1, s * 0.03), lineCap: .round))
        }
    }

    // MARK: 유적

    private static func column(_ c: inout GraphicsContext, _ s: CGFloat, broken: Bool) {
        groundShadow(&c, s, width: 0.28)
        let top: CGFloat = broken ? 0.42 : 0.18
        c.fill(poly([(0.24, 0.95), (0.24, 0.88), (0.76, 0.88), (0.76, 0.95)], s), with: .color(Palette.marble))
        c.fill(poly([(0.34, 0.88), (0.34, top + 0.06), (0.66, top + 0.06), (0.66, 0.88)], s), with: .color(Palette.marble))
        c.fill(poly([(0.56, 0.88), (0.56, top + 0.06), (0.66, top + 0.06), (0.66, 0.88)], s), with: .color(Palette.marbleShade))
        for x in [0.42, 0.5] as [CGFloat] {
            var flute = Path()
            flute.move(to: p(x, top + 0.1, s))
            flute.addLine(to: p(x, 0.85, s))
            c.stroke(flute, with: .color(Palette.marbleShade.opacity(0.7)), lineWidth: max(0.8, s * 0.015))
        }
        if broken {
            c.fill(poly([(0.34, top + 0.06), (0.42, top - 0.02), (0.5, top + 0.04), (0.58, top - 0.04), (0.66, top + 0.06)], s),
                   with: .color(Palette.marble))
            c.fill(poly([(0.72, 0.95), (0.76, 0.8), (0.98, 0.84), (0.96, 0.95)], s), with: .color(Palette.marbleShade))
        } else {
            c.fill(poly([(0.26, top + 0.06), (0.3, top), (0.7, top), (0.74, top + 0.06)], s), with: .color(Palette.marble))
            c.fill(poly([(0.22, top), (0.22, top - 0.05), (0.78, top - 0.05), (0.78, top)], s), with: .color(Palette.marbleShade))
        }
    }

    private static func arch(_ c: inout GraphicsContext, _ s: CGFloat) {
        groundShadow(&c, s, width: 0.42)
        var shape = Path()
        shape.move(to: p(0.12, 0.95, s))
        shape.addLine(to: p(0.12, 0.42, s))
        shape.addArc(center: p(0.5, 0.42, s), radius: 0.38 * s, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        shape.addLine(to: p(0.88, 0.95, s))
        shape.addLine(to: p(0.68, 0.95, s))
        shape.addLine(to: p(0.68, 0.46, s))
        shape.addArc(center: p(0.5, 0.46, s), radius: 0.18 * s, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: true)
        shape.addLine(to: p(0.32, 0.95, s))
        shape.closeSubpath()
        c.fill(shape, with: .color(Palette.marble))
        c.fill(poly([(0.68, 0.95), (0.68, 0.46), (0.88, 0.42), (0.88, 0.95)], s), with: .color(Palette.marbleShade))
        c.fill(poly([(0.44, 0.04), (0.56, 0.04), (0.54, 0.12), (0.46, 0.12)], s), with: .color(Palette.marbleShade))
        c.fill(circle(0.2, 0.7, 0.04, s), with: .color(Palette.leaf.opacity(0.8)))
        c.fill(circle(0.25, 0.76, 0.05, s), with: .color(Palette.leafDark.opacity(0.8)))
    }

    // MARK: 수정

    private static func crystal(_ c: inout GraphicsContext, _ s: CGFloat, x: CGFloat, height: CGFloat, width: CGFloat) {
        let bottom: CGFloat = 0.95
        let top = bottom - height
        let half = width / 2
        c.fill(poly([(x - half, bottom), (x - half, top + width * 0.6), (x, top), (x + half, top + width * 0.6), (x + half, bottom)], s),
               with: .color(Palette.crystal))
        c.fill(poly([(x, top), (x + half, top + width * 0.6), (x + half, bottom), (x, bottom)], s), with: .color(Palette.crystalDark))
        c.fill(poly([(x - half * 0.6, bottom - 0.04), (x - half * 0.6, top + width * 0.6), (x - half * 0.1, top + width * 0.3),
                     (x - half * 0.1, bottom - 0.04)], s),
               with: .color(Palette.crystalLight.opacity(0.7)))
    }

    private static func crystals(_ c: inout GraphicsContext, _ s: CGFloat) {
        groundShadow(&c, s, width: 0.36)
        crystal(&c, s, x: 0.28, height: 0.5, width: 0.2)
        crystal(&c, s, x: 0.72, height: 0.42, width: 0.18)
        crystal(&c, s, x: 0.5, height: 0.8, width: 0.24)
        c.fill(circle(0.38, 0.32, 0.025, s), with: .color(.white.opacity(0.9)))
    }

    // MARK: 하늘

    private static func sparkle(_ c: inout GraphicsContext, _ s: CGFloat, x: CGFloat, y: CGFloat, r: CGFloat, color: Color) {
        let inner = r * 0.28
        c.fill(poly([(x, y - r), (x + inner, y - inner), (x + r, y), (x + inner, y + inner),
                     (x, y + r), (x - inner, y + inner), (x - r, y), (x - inner, y - inner)], s),
               with: .color(color))
    }

    private static func star(_ c: inout GraphicsContext, _ s: CGFloat) {
        c.fill(circle(0.5, 0.5, 0.22, s), with: .color(Palette.starlight.opacity(0.15)))
        sparkle(&c, s, x: 0.5, y: 0.5, r: 0.42, color: Palette.starlight)
        sparkle(&c, s, x: 0.82, y: 0.2, r: 0.12, color: Palette.starlight.opacity(0.8))
        sparkle(&c, s, x: 0.18, y: 0.78, r: 0.09, color: Palette.starlight.opacity(0.7))
    }

    private static func moon(_ c: inout GraphicsContext, _ s: CGFloat) {
        c.fill(circle(0.5, 0.5, 0.42, s), with: .color(Palette.starlight.opacity(0.12)))
        let crescent = circle(0.5, 0.5, 0.32, s).subtracting(circle(0.64, 0.4, 0.27, s))
        c.fill(crescent, with: .color(Palette.starlight))
        c.fill(circle(0.32, 0.6, 0.04, s), with: .color(Color(red: 0.88, green: 0.78, blue: 0.48)))
        sparkle(&c, s, x: 0.8, y: 0.72, r: 0.08, color: Palette.starlight.opacity(0.8))
    }

    // MARK: 탑

    private static func tower(_ c: inout GraphicsContext, _ s: CGFloat) {
        groundShadow(&c, s, width: 0.3)
        c.fill(poly([(0.3, 0.95), (0.34, 0.3), (0.66, 0.3), (0.7, 0.95)], s), with: .color(Palette.marble))
        c.fill(poly([(0.54, 0.3), (0.66, 0.3), (0.7, 0.95), (0.56, 0.95)], s), with: .color(Palette.marbleShade))
        for i in 0..<4 {
            let x = 0.3 + CGFloat(i) * 0.12
            c.fill(poly([(x, 0.3), (x, 0.2), (x + 0.08, 0.2), (x + 0.08, 0.3)], s), with: .color(Palette.marble))
        }
        c.fill(poly([(0.28, 0.32), (0.28, 0.28), (0.72, 0.28), (0.72, 0.32)], s), with: .color(Palette.marbleShade))
        var window = Path()
        window.move(to: p(0.44, 0.62, s))
        window.addLine(to: p(0.44, 0.52, s))
        window.addArc(center: p(0.5, 0.52, s), radius: 0.06 * s, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        window.addLine(to: p(0.56, 0.62, s))
        window.closeSubpath()
        c.fill(window, with: .color(Palette.starlight))
        c.fill(poly([(0.44, 0.95), (0.44, 0.84), (0.56, 0.84), (0.56, 0.95)], s), with: .color(Palette.barkDark))
        var pole = Path()
        pole.move(to: p(0.5, 0.2, s))
        pole.addLine(to: p(0.5, 0.02, s))
        c.stroke(pole, with: .color(Palette.barkDark), lineWidth: max(1, s * 0.02))
        c.fill(poly([(0.5, 0.03), (0.7, 0.07), (0.5, 0.11)], s), with: .color(Color(red: 0.86, green: 0.30, blue: 0.24)))
    }

    private static func pennant(_ c: inout GraphicsContext, _ s: CGFloat) {
        var pole = Path()
        pole.move(to: p(0.3, 0.95, s))
        pole.addLine(to: p(0.3, 0.1, s))
        c.stroke(pole, with: .color(Palette.barkDark), style: StrokeStyle(lineWidth: max(1.5, s * 0.04), lineCap: .round))
        var flag = Path()
        flag.move(to: p(0.31, 0.12, s))
        flag.addQuadCurve(to: p(0.86, 0.24, s), control: p(0.58, 0.08, s))
        flag.addQuadCurve(to: p(0.31, 0.42, s), control: p(0.56, 0.36, s))
        flag.closeSubpath()
        c.fill(flag, with: .color(Color(red: 0.86, green: 0.67, blue: 0.30)))
        c.fill(circle(0.3, 0.08, 0.04, s), with: .color(Palette.starlight))
        c.fill(ellipse(0.3, 0.95, 0.12, 0.03, s), with: .color(Palette.shadow))
    }

    // MARK: 지도 표지

    private static func cottage(_ c: inout GraphicsContext, _ s: CGFloat) {
        groundShadow(&c, s, width: 0.4)
        c.fill(poly([(0.72, 0.3), (0.72, 0.14), (0.8, 0.14), (0.8, 0.38)], s), with: .color(Palette.stoneDark))
        c.fill(circle(0.8, 0.08, 0.04, s), with: .color(Color.white.opacity(0.25)))
        c.fill(poly([(0.2, 0.94), (0.2, 0.52), (0.8, 0.52), (0.8, 0.94)], s), with: .color(Palette.marble))
        c.fill(poly([(0.58, 0.94), (0.58, 0.52), (0.8, 0.52), (0.8, 0.94)], s), with: .color(Palette.marbleShade))
        c.fill(poly([(0.08, 0.56), (0.5, 0.2), (0.92, 0.56)], s), with: .color(Palette.clay))
        c.fill(poly([(0.5, 0.2), (0.92, 0.56), (0.5, 0.56)], s), with: .color(Palette.clayDark))
        c.fill(poly([(0.42, 0.94), (0.42, 0.7), (0.58, 0.7), (0.58, 0.94)], s), with: .color(Palette.barkDark))
        c.fill(poly([(0.26, 0.74), (0.26, 0.62), (0.36, 0.62), (0.36, 0.74)], s), with: .color(Palette.starlight))
        c.fill(poly([(0.64, 0.74), (0.64, 0.62), (0.74, 0.62), (0.74, 0.74)], s), with: .color(Palette.starlight.opacity(0.8)))
    }

    private static func crown(_ c: inout GraphicsContext, _ s: CGFloat) {
        let gold = Color(red: 0.93, green: 0.74, blue: 0.33)
        let goldDark = Color(red: 0.76, green: 0.55, blue: 0.20)
        c.fill(circle(0.5, 0.55, 0.42, s), with: .color(Palette.starlight.opacity(0.12)))
        c.fill(poly([(0.14, 0.78), (0.1, 0.34), (0.32, 0.54), (0.5, 0.22), (0.68, 0.54), (0.9, 0.34), (0.86, 0.78)], s),
               with: .color(gold))
        c.fill(poly([(0.5, 0.22), (0.68, 0.54), (0.9, 0.34), (0.86, 0.78), (0.5, 0.78)], s), with: .color(goldDark))
        c.fill(poly([(0.14, 0.78), (0.86, 0.78), (0.86, 0.88), (0.14, 0.88)], s), with: .color(goldDark))
        c.fill(circle(0.1, 0.32, 0.05, s), with: .color(gold))
        c.fill(circle(0.5, 0.2, 0.06, s), with: .color(gold))
        c.fill(circle(0.9, 0.32, 0.05, s), with: .color(goldDark))
        c.fill(circle(0.5, 0.66, 0.06, s), with: .color(Color(red: 0.86, green: 0.30, blue: 0.30)))
        c.fill(circle(0.3, 0.68, 0.04, s), with: .color(Palette.crystalLight))
        c.fill(circle(0.7, 0.68, 0.04, s), with: .color(Palette.crystalLight))
    }

    private static func padlock(_ c: inout GraphicsContext, _ s: CGFloat) {
        var shackle = Path()
        shackle.move(to: p(0.32, 0.5, s))
        shackle.addLine(to: p(0.32, 0.36, s))
        shackle.addArc(center: p(0.5, 0.36, s), radius: 0.18 * s, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        shackle.addLine(to: p(0.68, 0.5, s))
        c.stroke(shackle, with: .color(Palette.stone), style: StrokeStyle(lineWidth: max(2, s * 0.08), lineCap: .round))
        c.fill(Path(roundedRect: CGRect(x: 0.2 * s, y: 0.48 * s, width: 0.6 * s, height: 0.44 * s), cornerRadius: 0.08 * s),
               with: .color(Palette.bark))
        c.fill(Path(roundedRect: CGRect(x: 0.5 * s, y: 0.48 * s, width: 0.3 * s, height: 0.44 * s), cornerRadius: 0.08 * s),
               with: .color(Palette.barkDark))
        c.fill(circle(0.5, 0.66, 0.06, s), with: .color(Palette.basalt))
        c.fill(poly([(0.47, 0.68), (0.53, 0.68), (0.54, 0.8), (0.46, 0.8)], s), with: .color(Palette.basalt))
    }

    private static func fog(_ c: inout GraphicsContext, _ s: CGFloat) {
        let mist = Palette.cloudShade
        c.fill(circle(0.36, 0.42, 0.16, s), with: .color(mist.opacity(0.7)))
        c.fill(circle(0.58, 0.36, 0.2, s), with: .color(mist.opacity(0.8)))
        c.fill(ellipse(0.5, 0.5, 0.36, 0.1, s), with: .color(mist.opacity(0.8)))
        for (y, w, a) in [(0.66, 0.34, 0.6), (0.78, 0.26, 0.45)] as [(CGFloat, CGFloat, Double)] {
            c.fill(Path(roundedRect: CGRect(x: (0.5 - w) * s, y: (y - 0.035) * s, width: 2 * w * s, height: 0.07 * s),
                        cornerRadius: 0.035 * s),
                   with: .color(mist.opacity(a)))
        }
    }
}

/// 지역을 대표하는 둥근 그림: 하늘, 땅, 그리고 그 지역의 소품 하나
struct RegionEmblem: View {
    let region: Region
    var hidden = false
    var size: CGFloat = 46

    var body: some View {
        ZStack {
            Circle().fill(Theme.night)
            if hidden {
                Circle().fill(Theme.slot)
                PropView(prop: .padlock)
                    .frame(width: size * 0.5, height: size * 0.5)
            } else {
                // 밝은 하늘에 어두운 땅을 깔아 소품이 또렷하게 보이게 한다
                Circle().fill(region.tint.opacity(0.6))
                Circle().fill(LinearGradient(colors: [Color.white.opacity(0.32), Color.white.opacity(0.06)],
                                             startPoint: .top, endPoint: .bottom))
                Ellipse()
                    .fill(Color.black.opacity(0.32))
                    .frame(width: size * 1.3, height: size * 0.5)
                    .offset(y: size * 0.42)
                PropView(prop: region.emblem)
                    .frame(width: size * 0.74, height: size * 0.74)
                    .offset(y: size * 0.02)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(hidden ? Theme.hairline : region.tint, lineWidth: max(1.5, size * 0.05)))
        .accessibilityHidden(true)
    }
}
