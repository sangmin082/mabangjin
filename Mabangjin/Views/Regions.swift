import SwiftUI

/// 스테이지 지도의 지역. 크기·난이도 구간 하나가 지역 하나다.
/// 아래(초원)에서 위(마방진의 탑)로 올라가며, 아직 닿지 않은 지역은 안개에 가려 이름이 보이지 않는다.
struct Region {
    let name: LocalizedStringKey
    /// 지역을 대표하는 그림
    let symbol: String
    /// 길가에 흩어 놓는 그림들
    let scenery: [String]
    /// 땅 색
    let tint: Color

    static let all: [Region] = [
        Region(name: "초원", symbol: "leaf.fill", scenery: ["leaf.fill", "camera.macro", "tree.fill"],
               tint: Color(red: 0.42, green: 0.66, blue: 0.40)),
        Region(name: "숲", symbol: "tree.fill", scenery: ["tree.fill", "tree.fill", "leaf.fill"],
               tint: Color(red: 0.25, green: 0.52, blue: 0.36)),
        Region(name: "호숫가", symbol: "water.waves", scenery: ["water.waves", "fish.fill", "drop.fill"],
               tint: Color(red: 0.30, green: 0.55, blue: 0.76)),
        Region(name: "사막", symbol: "sun.max.fill", scenery: ["sun.max.fill", "triangle.fill", "wind"],
               tint: Color(red: 0.86, green: 0.67, blue: 0.40)),
        Region(name: "붉은 협곡", symbol: "mountain.2.fill", scenery: ["mountain.2.fill", "triangle.fill", "sun.haze.fill"],
               tint: Color(red: 0.80, green: 0.44, blue: 0.32)),
        Region(name: "안개 늪", symbol: "cloud.fog.fill", scenery: ["cloud.fog.fill", "drop.fill", "leaf.fill"],
               tint: Color(red: 0.36, green: 0.58, blue: 0.53)),
        Region(name: "설원", symbol: "snowflake", scenery: ["snowflake", "mountain.2.fill", "snowflake"],
               tint: Color(red: 0.72, green: 0.85, blue: 0.96)),
        Region(name: "화산", symbol: "flame.fill", scenery: ["flame.fill", "mountain.2.fill", "smoke.fill"],
               tint: Color(red: 0.92, green: 0.40, blue: 0.24)),
        Region(name: "구름 섬", symbol: "cloud.fill", scenery: ["cloud.fill", "wind", "bird.fill"],
               tint: Color(red: 0.62, green: 0.74, blue: 0.94)),
        Region(name: "고대 유적", symbol: "building.columns.fill", scenery: ["building.columns.fill", "scroll.fill", "hexagon.fill"],
               tint: Color(red: 0.74, green: 0.67, blue: 0.54)),
        Region(name: "수정 동굴", symbol: "diamond.fill", scenery: ["diamond.fill", "sparkle", "rhombus.fill"],
               tint: Color(red: 0.64, green: 0.50, blue: 0.92)),
        Region(name: "별빛 하늘", symbol: "moon.stars.fill", scenery: ["moon.stars.fill", "star.fill", "sparkles"],
               tint: Color(red: 0.44, green: 0.48, blue: 0.88)),
        Region(name: "마방진의 탑", symbol: "crown.fill", scenery: ["crown.fill", "sparkles", "star.fill"],
               tint: Theme.gold),
    ]

    static func of(level: Int) -> Region {
        all[min(Levels.segment(level), all.count - 1)]
    }

    static func of(segment: Int) -> Region {
        all[min(max(segment, 0), all.count - 1)]
    }
}
