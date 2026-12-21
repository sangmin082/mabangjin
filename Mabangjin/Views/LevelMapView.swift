import SwiftUI

/// 스테이지 지도: 1번부터 차례로 깨는 한 줄 길. 깬 단계는 별, 지금 단계는 금빛, 남은 단계는 잠김.
struct LevelMapView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var hearts = Hearts.shared
    @ObservedObject private var ads = Ads.shared
    @ObservedObject private var store = Store.shared
    @State private var playing: Int?
    @State private var noHearts = false
    /// 게임에서 돌아오면 진행을 다시 읽는다
    @State private var tick = 0

    var body: some View {
        ZStack {
            Theme.night.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        map
                            .padding(.vertical, 24)
                    }
                    .onAppear {
                        proxy.scrollTo(Levels.unlocked, anchor: .center)
                    }
                    .onChange(of: tick) { _, _ in
                        withAnimation { proxy.scrollTo(Levels.unlocked, anchor: .center) }
                    }
                }
            }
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

    // MARK: - 머리글: 뒤로, 진행, 하트

    private var header: some View {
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
        .padding(.horizontal, 4)
        .padding(.trailing, 12)
    }

    private var progressText: Text {
        _ = tick
        return Text("\(Levels.cleared)/\(Levels.count)단계, 별 \(Levels.totalStars)개")
    }

    private var heartBadge: some View {
        HStack(spacing: 10) {
            if !hearts.unlimited, hearts.count < Hearts.maximum, ads.enabled {
                Button {
                    watchAdForHeart()
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(Theme.gold)
                }
                .accessibilityLabel(Text("광고 보고 하트 1개 받기"))
                .accessibilityIdentifier("heart-ad")
            }
            VStack(alignment: .trailing, spacing: 1) {
                HStack(spacing: 4) {
                    Image(systemName: "heart.fill")
                        .foregroundStyle(Theme.vermilion)
                    if hearts.unlimited {
                        Image(systemName: "infinity")
                            .font(.system(.body, weight: .bold))
                            .foregroundStyle(Theme.text)
                    } else {
                        Text(verbatim: "\(hearts.count)")
                            .font(.system(.body, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(Theme.text)
                    }
                }
                if !hearts.unlimited, let next = hearts.nextRefill {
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
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("hearts")
        }
    }

    // MARK: - 지도

    private var map: some View {
        _ = tick
        let unlocked = Levels.unlocked
        return LazyVStack(spacing: 0) {
            ForEach(1...Levels.count, id: \.self) { level in
                VStack(spacing: 0) {
                    if Levels.startsSegment(level) {
                        segmentLabel(level)
                    }
                    node(level, unlocked: unlocked)
                        .offset(x: Self.offset(level))
                        .padding(.vertical, 10)
                        .id(level)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// 지그재그 길
    private static func offset(_ level: Int) -> CGFloat {
        CGFloat(sin(Double(level) * 0.9)) * 84
    }

    private func segmentLabel(_ level: Int) -> some View {
        let spec = Levels.spec(level)
        return HStack(spacing: 10) {
            Rectangle().fill(Theme.hairline).frame(height: 1)
            (Text(verbatim: "\(spec.n)×\(spec.n) ") + Text(spec.difficulty.label))
                .font(.system(.subheadline, design: .serif).weight(.semibold))
                .foregroundStyle(Theme.textSoft)
                .fixedSize()
            Rectangle().fill(Theme.hairline).frame(height: 1)
        }
        .padding(.horizontal, 32)
        .padding(.top, level == 1 ? 0 : 18)
        .padding(.bottom, 8)
    }

    private func node(_ level: Int, unlocked: Int) -> some View {
        let locked = level > unlocked
        let current = level == unlocked
        let stars = Levels.stars(level)
        let size: CGFloat = current ? 68 : 56
        return Button {
            guard !locked else { return }
            if hearts.canPlay {
                playing = level
            } else {
                noHearts = true
            }
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    Circle()
                        .fill(locked ? Theme.slot : (current ? Theme.gold : Theme.parchment))
                    if current {
                        Circle()
                            .strokeBorder(Theme.gold.opacity(0.35), lineWidth: 6)
                            .padding(-8)
                    }
                    if locked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.textSoft)
                    } else {
                        Text(verbatim: "\(level)")
                            .font(.system(size: current ? 24 : 20, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Theme.ink)
                            .minimumScaleFactor(0.6)
                    }
                }
                .frame(width: size, height: size)
                if !locked, !current {
                    StarRow(stars: stars, size: 10)
                } else {
                    Color.clear.frame(height: 12)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .accessibilityIdentifier("level-\(level)")
        .accessibilityLabel(Text(verbatim: "\(level)"))
    }

    private func watchAdForHeart() {
        ads.showRewarded { earned in
            if earned { hearts.gain() }
        }
    }
}
