import SwiftUI
import UIKit

/// 스테이지 지도: 1단계가 맨 아래, 위로 올라가며 지역을 하나씩 개척하는 모험 지도.
/// 지역마다 땅 색과 풍경이 다르고, 아직 닿지 않은 지역은 안개에 가려 이름이 보이지 않는다.
/// 지역의 마지막 단계는 관문(왕관), 지금 단계에는 깃발이 꽂혀 있다.
struct LevelMapView: View {
    @ObservedObject private var hearts = Hearts.shared
    @ObservedObject private var ads = Ads.shared
    @ObservedObject private var store = Store.shared
    @State private var playing: Int?
    @State private var noHearts = false
    /// 게임에서 돌아오면 진행을 다시 읽는다
    @State private var tick = 0
    /// 지금 단계로 옮겨졌는가
    @State private var positioned = false
    /// 지도 스크롤뷰와 지금 단계의 자리
    @State private var scroller = MapScroller()
    private static let mapSpace = "map"
    /// UI 테스트가 읽는 스크롤 상태 (임시 진단)
    @State private var debug = ""

    /// 한 단계가 차지하는 높이와 지역 경계(표지판)의 높이
    private static let rowHeight: CGFloat = 104
    private static let borderHeight: CGFloat = 132
    /// 길이 좌우로 흔들리는 폭
    private static let swing: CGFloat = 88

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                Theme.night.ignoresSafeArea()
                VStack(spacing: 0) {
                    header
                    // 스크롤뷰와 내용을 함께 위아래로 뒤집는다. 보이는 모습은 같지만
                    // 스크롤의 처음 자리가 지도의 아래쪽(출발점)이 된다
                    ScrollView(showsIndicators: false) {
                        map
                            .padding(.bottom, 150)
                            .background {
                                GeometryReader { geo in
                                    Color.clear
                                        .onAppear { scroller.mapHeight = geo.size.height }
                                        .onChange(of: geo.size.height) { _, height in scroller.mapHeight = height }
                                }
                            }
                            .background(ScrollViewFinder { scroller.view = $0 })
                            .coordinateSpace(name: Self.mapSpace)
                            .scaleEffect(x: 1, y: -1)
                    }
                    .scaleEffect(x: 1, y: -1)
                    // 처음에는 지금 단계로 옮긴 뒤에 보여 준다
                    .opacity(positioned ? 1 : 0)
                    .task(id: tick) {
                        // SwiftUI의 scrollTo는 탭 첫 화면에서 듣지 않아, 스크롤뷰의 위치를 직접 정한다.
                        // 지도가 그려질 때까지 몇 번 더 맞춘다
                        scroller.arm()
                        for delay in [30, 200, 500, 1000, 2500] {
                            try? await Task.sleep(for: .milliseconds(delay))
                            guard !Task.isCancelled else { return }
                            scroller.centerCurrent()
                            positioned = true
                            debug = scroller.debugText
                        }
                    }
                }
                playButton
                Text(verbatim: debug)
                    .font(.system(size: 1))
                    .opacity(0.01)
                    .allowsHitTesting(false)
                    .accessibilityIdentifier("map-debug")
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $playing) { level in
                GameScreen(mode: .level(level))
            }
            .onAppear {
                hearts.refresh()
                tick += 1
            }
            .alert("하트가 없습니다", isPresented: $noHearts) {
                if ads.enabled {
                    Button("광고 보고 하트 1개 받기") { watchAdForHeart() }
                    Button("광고 제거 (하트 무제한)") { Task { await store.buy() } }
                }
                Button("닫기", role: .cancel) {}
            } message: {
                Text("하트는 30분마다 하나씩 다시 찹니다")
            }
        }
    }

    // MARK: - 머리글: 지금 지역, 진행, 하트

    private var header: some View {
        _ = tick
        let level = Levels.unlocked
        let region = Region.of(level: level)
        let segment = Levels.segment(level)
        return VStack(spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: region.symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Theme.night)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(region.tint))
                VStack(alignment: .leading, spacing: 2) {
                    Text(region.name)
                        .font(.system(size: 22, weight: .black, design: .serif))
                        .foregroundStyle(Theme.text)
                    Text("지역 \(segment + 1)/\(Levels.segmentCount), 별 \(Levels.totalStars)개")
                        .font(.caption)
                        .foregroundStyle(Theme.textSoft)
                }
                Spacer()
                heartBadge
            }
            progressBar
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 12)
    }

    private var progressBar: some View {
        _ = tick
        let ratio = CGFloat(Levels.cleared) / CGFloat(Levels.count)
        return HStack(spacing: 8) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.slot)
                    Capsule()
                        .fill(LinearGradient(colors: [Theme.gold.opacity(0.7), Theme.gold],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(6, geo.size.width * ratio))
                }
            }
            .frame(height: 5)
            Text(verbatim: "\(Levels.cleared)/\(Levels.count)")
                .font(.caption2.monospacedDigit().weight(.semibold))
                .foregroundStyle(Theme.textSoft)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("map-progress")
        .accessibilityLabel(Text(verbatim: "\(Levels.cleared)"))
    }

    private var heartBadge: some View {
        HStack(spacing: 8) {
            if !hearts.unlimited, hearts.count < Hearts.maximum, ads.enabled {
                Button {
                    watchAdForHeart()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Theme.gold))
                }
                .accessibilityLabel(Text("광고 보고 하트 1개 받기"))
                .accessibilityIdentifier("heart-ad")
            }
            HStack(spacing: 6) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.vermilion)
                if hearts.unlimited {
                    Image(systemName: "infinity")
                        .font(.system(.subheadline, weight: .bold))
                        .foregroundStyle(Theme.text)
                } else {
                    Text(verbatim: "\(hearts.count)")
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.text)
                    if let next = hearts.nextRefill {
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            Text(verbatim: clock(Int(next.timeIntervalSince(context.date).rounded(.up))))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(Theme.textSoft)
                                .onChange(of: context.date >= next) { _, passed in
                                    if passed { hearts.refresh() }
                                }
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(Theme.slate))
            .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 1))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("hearts")
        }
    }

    // MARK: - 지도 (위가 높은 단계)

    private var map: some View {
        _ = tick
        let unlocked = Levels.unlocked
        let reached = Levels.segment(unlocked)
        // 지도는 지금 지역의 바로 다음 지역(안개 속)까지만 그려진다. 그 위는 아직 아무도 모른다
        let top = reached + 1 < Levels.segmentCount
            ? Levels.range(ofSegment: reached + 1).upperBound
            : Levels.count
        return VStack(spacing: 0) {
            summit(revealed: reached == Levels.segmentCount - 1, last: top == Levels.count)
            ForEach((1...top).reversed(), id: \.self) { level in
                row(level, unlocked: unlocked, reached: reached)
                    .id(level)
            }
            trailhead
        }
        .frame(maxWidth: .infinity)
    }

    /// 길의 가로 위치 (화면 가운데 기준)
    private static func offset(_ level: Int) -> CGFloat {
        CGFloat(sin(Double(level) * 0.75)) * swing
    }

    /// 한 단계: 위에 노드, 지역이 시작되는 단계면 아래에 경계 표지판.
    /// 땅(지역 색), 풍경, 안개를 깔고, 노드에서 아래 단계 노드까지 길을 긋는다.
    private func row(_ level: Int, unlocked: Int, reached: Int) -> some View {
        let border = Levels.startsSegment(level)
        let height = Self.rowHeight + (border ? Self.borderHeight : 0)
        let segment = Levels.segment(level)
        let region = Region.of(segment: segment)
        let hidden = segment > reached
        return VStack(spacing: 0) {
            node(level, unlocked: unlocked)
                .offset(x: Self.offset(level))
                .frame(height: Self.rowHeight)
            if border {
                RegionSign(segment: segment, hidden: hidden)
                    .frame(height: Self.borderHeight)
            }
        }
        .frame(maxWidth: .infinity)
        .background {
            ZStack(alignment: .top) {
                // 땅: 지역 색을 옅게. 경계에서는 아래 지역 색으로 이어진다
                VStack(spacing: 0) {
                    Rectangle().fill(region.tint.opacity(hidden ? 0.05 : 0.13))
                        .frame(height: Self.rowHeight)
                    if border {
                        LinearGradient(colors: [region.tint.opacity(hidden ? 0.05 : 0.13),
                                                Region.of(segment: segment - 1).tint.opacity(segment - 1 > reached ? 0.05 : 0.13)],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: Self.borderHeight)
                    }
                }
                Scenery(level: level, region: region, hidden: hidden,
                        avoid: Self.offset(level), height: Self.rowHeight)
                    .frame(height: Self.rowHeight)
            }
        }
        .background(alignment: .top) {
            if level > 1 {
                trail(from: level, rowHeight: height, walked: level <= unlocked)
                    .frame(height: height + Self.rowHeight / 2, alignment: .top)
                    .allowsHitTesting(false)
            }
        }
    }

    /// 이 단계에서 바로 아래 단계까지 굽은 길
    private func trail(from level: Int, rowHeight: CGFloat, walked: Bool) -> some View {
        Canvas { context, size in
            let mid = size.width / 2
            let start = CGPoint(x: mid + Self.offset(level), y: Self.rowHeight / 2)
            let end = CGPoint(x: mid + Self.offset(level - 1), y: rowHeight + Self.rowHeight / 2)
            let bend = (end.y - start.y) * 0.5
            var path = Path()
            path.move(to: start)
            path.addCurve(to: end,
                          control1: CGPoint(x: start.x, y: start.y + bend),
                          control2: CGPoint(x: end.x, y: end.y - bend))
            if walked {
                context.stroke(path, with: .color(Theme.gold.opacity(0.22)), style: StrokeStyle(lineWidth: 14, lineCap: .round))
                context.stroke(path, with: .color(Theme.gold), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            } else {
                // 아직 안 간 길: 발자국 같은 점선
                context.stroke(path, with: .color(Theme.parchment.opacity(0.28)),
                               style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [0.5, 11]))
            }
        }
    }

    /// 지도 맨 위: 마방진의 탑 꼭대기, 또는 아직 그려지지 않은 너머
    private func summit(revealed: Bool, last: Bool) -> some View {
        VStack(spacing: 6) {
            Image(systemName: revealed ? "crown.fill" : last ? "questionmark" : "cloud.fog.fill")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(revealed ? Theme.gold : Theme.textSoft.opacity(0.5))
            Text(revealed ? "정상" : last ? "끝에 무엇이 있을까요" : "이 너머는 아직 지도에 없습니다")
                .font(.system(.footnote, design: .serif).weight(.semibold))
                .foregroundStyle(Theme.textSoft)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 150)
        .padding(.bottom, 30)
    }

    /// 지도 맨 아래: 출발점
    private var trailhead: some View {
        VStack(spacing: 4) {
            Image(systemName: "house.fill")
                .font(.system(size: 18))
                .foregroundStyle(Theme.parchment.opacity(0.7))
            Text("출발")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.textSoft)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 10)
    }

    private func node(_ level: Int, unlocked: Int) -> some View {
        let locked = level > unlocked
        let current = level == unlocked
        let gate = Levels.range(ofSegment: Levels.segment(level)).upperBound == level
        return Button {
            guard !locked else { return }
            if hearts.canPlay {
                playing = level
            } else {
                noHearts = true
            }
        } label: {
            if current {
                CurrentNode(level: level, gate: gate)
                    .background {
                        GeometryReader { geo in
                            let frame = geo.frame(in: .named(Self.mapSpace))
                            Color.clear
                                .onAppear { scroller.currentY = frame.midY }
                                .onChange(of: frame.midY) { _, y in scroller.currentY = y }
                        }
                    }
            } else if locked {
                LockedNode(level: level, gate: gate)
            } else {
                ClearedNode(level: level, stars: Levels.stars(level), gate: gate)
            }
        }
        .buttonStyle(.plain)
        .disabled(locked)
        // 잠긴 버튼은 흐려지므로, 뒤에 불투명한 바탕을 깔아 길이 비치지 않게 한다
        .background {
            if locked {
                Circle().fill(Theme.night).frame(width: gate ? 60 : 48, height: gate ? 60 : 48)
            }
        }
        .accessibilityIdentifier("level-\(level)")
        .accessibilityLabel(Text(verbatim: "\(level)"))
    }

    // MARK: - 지금 단계 바로 시작

    private var playButton: some View {
        _ = tick
        let level = Levels.unlocked
        let spec = Levels.spec(level)
        return Button {
            if hearts.canPlay {
                playing = level
            } else {
                noHearts = true
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "play.fill")
                Text("\(level)단계 도전")
                Text(verbatim: "\(spec.n)×\(spec.n)")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .opacity(0.6)
            }
        }
        .buttonStyle(GoldButtonStyle(filled: true))
        .shadow(color: .black.opacity(0.45), radius: 16, y: 6)
        .padding(.horizontal, 40)
        .padding(.bottom, 14)
        .accessibilityIdentifier("play-current")
    }

    private func watchAdForHeart() {
        ads.showRewarded { earned in
            if earned { hearts.gain() }
        }
    }
}

// MARK: - 지역 경계 표지판

/// 지역이 시작되는 곳의 표지판. 아직 닿지 않은 지역은 안개 속 '미지의 땅'
private struct RegionSign: View {
    let segment: Int
    let hidden: Bool

    var body: some View {
        let region = Region.of(segment: segment)
        let range = Levels.range(ofSegment: segment)
        let spec = Levels.spec(range.lowerBound)
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(hidden ? Theme.slot : region.tint)
                    .frame(width: 46, height: 46)
                    .shadow(color: (hidden ? Color.clear : region.tint).opacity(0.6), radius: 10)
                Image(systemName: hidden ? "lock.fill" : region.symbol)
                    .font(.system(size: hidden ? 16 : 20, weight: .bold))
                    .foregroundStyle(hidden ? Theme.textSoft : Theme.night)
            }
            Group {
                if hidden {
                    Text("미지의 땅")
                } else {
                    Text(region.name)
                }
            }
            .font(.system(size: 19, weight: .black, design: .serif))
            .foregroundStyle(hidden ? Theme.textSoft : Theme.text)
            (Text(verbatim: "\(spec.n)×\(spec.n) ") + Text(spec.difficulty.label)
                + Text(verbatim: "  \(range.lowerBound)–\(range.upperBound)"))
                .font(.caption.monospacedDigit())
                .foregroundStyle(Theme.textSoft)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Theme.night.opacity(0.85))
                .overlay(RoundedRectangle(cornerRadius: 18)
                    .strokeBorder((hidden ? Theme.hairline : region.tint.opacity(0.5)), lineWidth: 1))
        )
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("region-\(segment)")
    }
}

// MARK: - 풍경

/// 길을 피해 양옆에 흩어 놓은 지역 풍경. 단계 번호로 자리가 정해져 늘 같은 모습이다.
private struct Scenery: View {
    let level: Int
    let region: Region
    let hidden: Bool
    /// 길이 지나가는 가로 위치 (피한다)
    let avoid: CGFloat
    let height: CGFloat

    var body: some View {
        GeometryReader { geo in
            let mid = geo.size.width / 2
            ForEach(0..<2, id: \.self) { i in
                let seed = Self.hash(level * 7 + i * 13)
                // 길 반대쪽에 하나, 같은 쪽 먼 가장자리에 하나
                let side: CGFloat = (avoid >= 0 ? -1 : 1) * (i == 0 ? 1 : -1)
                let distance: CGFloat = i == 0 ? 105 + CGFloat(seed % 50) : 150 + CGFloat(seed % 20)
                let x = min(max(mid + side * distance, 22), geo.size.width - 22)
                let y = height * (0.25 + CGFloat(seed % 50) / 100)
                let size = CGFloat(18 + seed % 20)
                Group {
                    if hidden {
                        Image(systemName: "cloud.fill")
                            .font(.system(size: size * 1.6))
                            .foregroundStyle(Color.white.opacity(0.045))
                    } else {
                        Image(systemName: region.scenery[(seed / 7) % region.scenery.count])
                            .font(.system(size: size))
                            .foregroundStyle(region.tint.opacity(0.42))
                            .rotationEffect(.degrees(Double(seed % 21) - 10))
                    }
                }
                .position(x: x, y: y)
                .accessibilityHidden(true)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static func hash(_ value: Int) -> Int {
        var x = UInt32(truncatingIfNeeded: value &* 2_654_435_761)
        x ^= x >> 13
        x = x &* 0x5bd1e995
        x ^= x >> 15
        return Int(x % 10_000)
    }
}

// MARK: - 노드

/// 깬 단계: 양피지 원 위에 별 세 개가 활처럼. 관문은 금빛 테와 왕관
private struct ClearedNode: View {
    let level: Int
    let stars: Int
    let gate: Bool

    var body: some View {
        let size: CGFloat = gate ? 64 : 56
        ZStack {
            Circle()
                .fill(Theme.parchment)
                .frame(width: size, height: size)
                .shadow(color: .black.opacity(0.4), radius: 4, y: 3)
            Circle()
                .strokeBorder(Theme.gold, lineWidth: gate || stars == 3 ? 3 : 0)
                .frame(width: size, height: size)
            Text(verbatim: "\(level)")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.6)
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: "star.fill")
                    .font(.system(size: i == 1 ? 13 : 11, weight: .bold))
                    .foregroundStyle(i < stars ? Theme.gold : Color.white.opacity(0.16))
                    .shadow(color: .black.opacity(0.5), radius: 1)
                    .offset(y: -(size / 2 + 8))
                    .rotationEffect(.degrees(Double(i - 1) * 32))
            }
        }
        .frame(width: 80, height: 88)
    }
}

/// 아직 못 간 단계: 어두운 돌. 관문은 왕관 자리
private struct LockedNode: View {
    let level: Int
    let gate: Bool

    var body: some View {
        let size: CGFloat = gate ? 60 : 48
        ZStack {
            Circle()
                .fill(Theme.slate)
                .frame(width: size, height: size)
            Circle()
                .strokeBorder(gate ? Theme.gold.opacity(0.35) : Theme.hairline, lineWidth: gate ? 2 : 1.5)
                .frame(width: size, height: size)
            if gate {
                Image(systemName: "crown.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.gold.opacity(0.45))
            } else {
                Text(verbatim: "\(level)")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textSoft.opacity(0.55))
            }
        }
        .frame(width: 80, height: 88)
    }
}

/// 지금 도전할 단계: 빛나는 금빛 원과 꽂힌 깃발
private struct CurrentNode: View {
    let level: Int
    let gate: Bool

    var body: some View {
        ZStack {
            // 맥박과 깃발은 phaseAnimator로 이 노드 안에서만 움직인다.
            // repeatForever를 withAnimation으로 걸면 같은 때 바뀐 스크롤 위치까지 끝없이 흔든다
            Circle()
                .fill(Theme.gold.opacity(0.2))
                .frame(width: 98, height: 98)
                .phaseAnimator([false, true]) { content, phase in
                    content
                        .scaleEffect(phase ? 1.08 : 0.84)
                        .opacity(phase ? 0.35 : 1)
                } animation: { _ in .easeInOut(duration: 1.3) }
            Circle()
                .fill(LinearGradient(colors: [Theme.gold, Theme.gold.opacity(0.78)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: 70, height: 70)
                .shadow(color: Theme.gold.opacity(0.55), radius: 14)
            Circle()
                .strokeBorder(Theme.parchment.opacity(0.9), lineWidth: 2.5)
                .frame(width: 62, height: 62)
            Text(verbatim: "\(level)")
                .font(.system(size: 25, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.6)
            // 깃발: 위아래로 살짝 들썩인다
            Image(systemName: gate ? "crown.fill" : "flag.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(gate ? Theme.gold : Theme.vermilion)
                .shadow(color: .black.opacity(0.5), radius: 2)
                .phaseAnimator([false, true]) { content, phase in
                    content.offset(x: 22, y: phase ? -46 : -42)
                } animation: { _ in .easeInOut(duration: 1.3) }
        }
        .frame(width: 98, height: 98)
    }
}

// MARK: - 스크롤 위치

/// 지도 스크롤뷰를 직접 움직인다. 바꿔도 화면을 다시 그리지 않도록 참조 타입에 담는다.
/// 탭 첫 화면에서는 앱이 막 뜬 뒤 시스템이 스크롤을 처음 자리로 되돌리는 일이 있어,
/// 사용자가 만지기 전까지 잠시 지켜보다가 되돌려지면 다시 지금 단계로 옮긴다
final class MapScroller {
    weak var view: UIScrollView? {
        didSet {
            guard view !== oldValue else { return }
            viewChanges += 1
            observation = view?.observe(\.contentOffset, options: [.new]) { [weak self] scroll, _ in
                DispatchQueue.main.async { self?.offsetChanged(scroll) }
            }
            if Date() < guardUntil { DispatchQueue.main.async { self.centerCurrent() } }
        }
    }
    /// 뒤집기 전 지도 안에서 지금 단계 노드의 가운데 높이
    var currentY: CGFloat?
    /// 뒤집기 전 지도 전체 높이
    var mapHeight: CGFloat = 0
    private var observation: NSKeyValueObservation?
    /// 이때까지는 저절로 되돌려지는 스크롤을 다시 잡는다
    private var guardUntil = Date.distantPast
    private var userMoved = false
    private(set) var resets = 0
    private(set) var viewChanges = 0

    var debugText: String {
        guard let view else { return "no-view y=\(currentY ?? -1) h=\(mapHeight)" }
        return "y=\(currentY ?? -1) h=\(mapHeight) off=\(view.contentOffset.y) target=\(target(in: view) ?? -1) size=\(view.contentSize.height) bounds=\(view.bounds.height) resets=\(resets) views=\(viewChanges) user=\(userMoved)"
    }

    /// 지도가 다시 보일 때마다 부른다: 몇 초 동안 지금 단계를 지킨다
    func arm() {
        userMoved = false
        guardUntil = Date().addingTimeInterval(5)
    }

    /// 스크롤뷰가 뒤집혀 있어 처음 자리(0)가 지도의 아래쪽이다
    private func target(in view: UIScrollView) -> CGFloat? {
        guard let currentY, mapHeight > 0 else { return nil }
        let insets = view.adjustedContentInset
        let lowest = -insets.top
        let highest = max(lowest, view.contentSize.height - view.bounds.height + insets.bottom)
        return min(max(mapHeight - currentY - view.bounds.height / 2, lowest), highest)
    }

    /// 지금 단계를 화면 가운데에 둔다
    func centerCurrent() {
        guard let view, let target = target(in: view) else { return }
        if abs(view.contentOffset.y - target) > 1 {
            view.setContentOffset(CGPoint(x: view.contentOffset.x, y: target), animated: false)
        }
    }

    private func offsetChanged(_ scroll: UIScrollView) {
        if scroll.isTracking || scroll.isDragging || scroll.isDecelerating { userMoved = true }
        guard scroll === view, !userMoved, Date() < guardUntil,
              let target = target(in: scroll), abs(scroll.contentOffset.y - target) > 40 else { return }
        resets += 1
        centerCurrent()
    }
}

/// 내용 안에 숨어 있다가 자신을 품은 UIScrollView를 찾아 알려 준다
private struct ScrollViewFinder: UIViewRepresentable {
    let found: (UIScrollView) -> Void

    func makeUIView(context: Context) -> FinderView {
        let view = FinderView()
        view.found = found
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: FinderView, context: Context) {
        view.found = found
    }

    final class FinderView: UIView {
        var found: ((UIScrollView) -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            DispatchQueue.main.async { [weak self] in
                var candidate = self?.superview
                while let view = candidate {
                    if let scroll = view as? UIScrollView {
                        self?.found?(scroll)
                        return
                    }
                    candidate = view.superview
                }
            }
        }
    }
}
