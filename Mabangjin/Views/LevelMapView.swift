import SwiftUI

/// 스테이지 지도: 1단계가 맨 아래, 위로 올라가며 깨는 굽은 길.
/// 지나온 길은 금빛, 앞으로 갈 길은 점선. 깬 단계는 별, 지금 단계는 빛나는 금빛 원.
struct LevelMapView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var hearts = Hearts.shared
    @ObservedObject private var ads = Ads.shared
    @ObservedObject private var store = Store.shared
    @State private var playing: Int?
    @State private var noHearts = false
    /// 게임에서 돌아오면 진행을 다시 읽는다
    @State private var tick = 0

    /// 한 단계가 차지하는 높이와 구간 이름판의 높이
    private static let rowHeight: CGFloat = 104
    private static let bannerHeight: CGFloat = 64
    /// 길이 좌우로 흔들리는 폭
    private static let swing: CGFloat = 92

    var body: some View {
        ZStack(alignment: .bottom) {
            background
            VStack(spacing: 0) {
                header
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        map
                            .padding(.top, 40)
                            .padding(.bottom, 120)
                    }
                    .defaultScrollAnchor(.bottom)
                    .onAppear {
                        proxy.scrollTo(Levels.unlocked, anchor: .center)
                    }
                    .onChange(of: tick) { _, _ in
                        withAnimation(.easeInOut(duration: 0.5)) {
                            proxy.scrollTo(Levels.unlocked, anchor: .center)
                        }
                    }
                }
            }
            playButton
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

    /// 밤하늘 바탕에 아래쪽이 은은하게 밝다
    private var background: some View {
        ZStack {
            Theme.night
            RadialGradient(colors: [Theme.gold.opacity(0.10), .clear],
                           center: .bottom, startRadius: 20, endRadius: 520)
        }
        .ignoresSafeArea()
    }

    // MARK: - 머리글: 뒤로, 진행, 하트

    private var header: some View {
        VStack(spacing: 8) {
            HStack(spacing: 0) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(.body, weight: .semibold))
                        .frame(width: 44, height: 44)
                }
                .foregroundStyle(Theme.gold)
                .accessibilityLabel(Text("나가기"))
                .accessibilityIdentifier("back")

                VStack(alignment: .leading, spacing: 1) {
                    Text("스테이지")
                        .font(.system(.headline, design: .serif))
                        .foregroundStyle(Theme.text)
                    progressText
                        .font(.caption)
                        .foregroundStyle(Theme.textSoft)
                }

                Spacer()

                heartBadge
            }
            progressBar
                .padding(.horizontal, 16)
        }
        .padding(.horizontal, 4)
        .padding(.trailing, 8)
        .padding(.bottom, 8)
        .background(Theme.night.opacity(0.92).ignoresSafeArea(edges: .top))
    }

    private var progressText: Text {
        _ = tick
        return Text("\(Levels.cleared)/\(Levels.count)단계, 별 \(Levels.totalStars)개")
    }

    private var progressBar: some View {
        _ = tick
        let ratio = CGFloat(Levels.cleared) / CGFloat(Levels.count)
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.slot)
                Capsule()
                    .fill(LinearGradient(colors: [Theme.gold.opacity(0.7), Theme.gold],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(6, geo.size.width * ratio))
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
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
        return LazyVStack(spacing: 0) {
            ForEach((1...Levels.count).reversed(), id: \.self) { level in
                row(level, unlocked: unlocked)
                    .id(level)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// 길의 가로 위치 (화면 가운데 기준)
    private static func offset(_ level: Int) -> CGFloat {
        CGFloat(sin(Double(level) * 0.75)) * swing
    }

    /// 한 단계: 위에 노드, 새 구간이 시작되면 아래에 구간 이름판. 노드에서 아래 단계 노드까지 길을 긋는다.
    private func row(_ level: Int, unlocked: Int) -> some View {
        let banner = Levels.startsSegment(level)
        let height = Self.rowHeight + (banner ? Self.bannerHeight : 0)
        return VStack(spacing: 0) {
            node(level, unlocked: unlocked)
                .offset(x: Self.offset(level))
                .frame(height: Self.rowHeight)
            if banner {
                segmentBanner(level)
                    .frame(height: Self.bannerHeight)
            }
        }
        .frame(maxWidth: .infinity)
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
                context.stroke(path, with: .color(Theme.gold.opacity(0.25)), style: StrokeStyle(lineWidth: 12, lineCap: .round))
                context.stroke(path, with: .color(Theme.gold), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            } else {
                context.stroke(path, with: .color(Theme.hairline),
                               style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [1, 9]))
            }
        }
    }

    /// 새 크기·난이도가 시작되는 곳의 이름판
    private func segmentBanner(_ level: Int) -> some View {
        let spec = Levels.spec(level)
        let last = (level...Levels.count).first { $0 == Levels.count || Levels.startsSegment($0 + 1) } ?? level
        return HStack(spacing: 10) {
            MiniGrid(n: spec.n)
            VStack(alignment: .leading, spacing: 1) {
                (Text(verbatim: "\(spec.n)×\(spec.n) ") + Text(spec.difficulty.label))
                    .font(.system(.subheadline, design: .serif).weight(.bold))
                    .foregroundStyle(Theme.text)
                Text(verbatim: "\(level)–\(last)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(Theme.textSoft)
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 16)
        .padding(.vertical, 8)
        .background(Capsule().fill(Theme.slate))
        .overlay(Capsule().strokeBorder(Theme.gold.opacity(0.35), lineWidth: 1))
    }

    private func node(_ level: Int, unlocked: Int) -> some View {
        let locked = level > unlocked
        let current = level == unlocked
        return Button {
            guard !locked else { return }
            if hearts.canPlay {
                playing = level
            } else {
                noHearts = true
            }
        } label: {
            if current {
                CurrentNode(level: level)
            } else if locked {
                Text(verbatim: "\(level)")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textSoft.opacity(0.6))
                    .frame(width: 50, height: 50)
                    .background(Circle().fill(Theme.slate))
                    .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 1.5))
            } else {
                ClearedNode(level: level, stars: Levels.stars(level))
            }
        }
        .buttonStyle(.plain)
        .disabled(locked)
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
        .padding(.bottom, 16)
        .accessibilityIdentifier("play-current")
    }

    private func watchAdForHeart() {
        ads.showRewarded { earned in
            if earned { hearts.gain() }
        }
    }
}

/// 깬 단계: 양피지 원 위에 별 세 개가 활처럼
private struct ClearedNode: View {
    let level: Int
    let stars: Int

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.parchment)
                .frame(width: 56, height: 56)
                .shadow(color: .black.opacity(0.35), radius: 4, y: 3)
            Circle()
                .strokeBorder(Theme.gold, lineWidth: stars == 3 ? 3 : 0)
                .frame(width: 56, height: 56)
            Text(verbatim: "\(level)")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.6)
            // 별: 원 위쪽에 -30°, 0°, 30°로
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: "star.fill")
                    .font(.system(size: i == 1 ? 13 : 11, weight: .bold))
                    .foregroundStyle(i < stars ? Theme.gold : Theme.slot)
                    .shadow(color: .black.opacity(0.5), radius: 1)
                    .offset(y: -36)
                    .rotationEffect(.degrees(Double(i - 1) * 32))
            }
        }
        .frame(width: 72, height: 80)
    }
}

/// 지금 도전할 단계: 크고 빛나는 금빛 원, 둘레가 천천히 숨 쉰다
private struct CurrentNode: View {
    let level: Int
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.gold.opacity(0.18))
                .frame(width: 96, height: 96)
                .scaleEffect(pulse ? 1.08 : 0.86)
                .opacity(pulse ? 0.4 : 1)
            Circle()
                .fill(LinearGradient(colors: [Theme.gold, Theme.gold.opacity(0.78)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: 72, height: 72)
                .shadow(color: Theme.gold.opacity(0.55), radius: 14)
            Circle()
                .strokeBorder(Theme.parchment.opacity(0.9), lineWidth: 2.5)
                .frame(width: 64, height: 64)
            Text(verbatim: "\(level)")
                .font(.system(size: 26, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.6)
        }
        .frame(width: 96, height: 96)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}

/// 구간 이름판의 작은 판 그림
private struct MiniGrid: View {
    let n: Int

    var body: some View {
        let cell: CGFloat = 26 / CGFloat(n)
        VStack(spacing: 1) {
            ForEach(0..<n, id: \.self) { r in
                HStack(spacing: 1) {
                    ForEach(0..<n, id: \.self) { c in
                        RoundedRectangle(cornerRadius: 1)
                            .fill((r + c).isMultiple(of: 2) ? Theme.gold : Theme.parchment.opacity(0.7))
                            .frame(width: cell, height: cell)
                    }
                }
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 5).fill(Theme.night))
        .accessibilityHidden(true)
    }
}
