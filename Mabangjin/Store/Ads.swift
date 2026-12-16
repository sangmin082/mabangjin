import AppTrackingTransparency
import GoogleMobileAds
import SwiftUI
import UserMessagingPlatform

/// AdMob 광고 단위. 앱 ID는 Info.plist의 GADApplicationIdentifier.
/// 개발(Debug) 빌드는 구글이 공개한 테스트용 ID를 쓴다 — 자기 광고를 누르면 계정이 정지될 수 있다.
enum AdUnit {
    #if DEBUG
    static let banner = "ca-app-pub-3940256099942544/2435281174"
    static let interstitial = "ca-app-pub-3940256099942544/4411468910"
    static let rewarded = "ca-app-pub-3940256099942544/1712485313"
    #else
    static let banner = "ca-app-pub-1063542820867439/3182322134"
    static let interstitial = "ca-app-pub-1063542820867439/9420427425"
    static let rewarded = "ca-app-pub-1063542820867439/3681015582"
    #endif
}

/// 광고: 게임 화면 아래 배너, 판 사이 전면 광고, 힌트용 보상형 광고.
/// "광고 제거"를 사면 모두 꺼진다.
@MainActor
final class Ads: NSObject, ObservableObject, FullScreenContentDelegate {
    static let shared = Ads()

    /// UI 테스트: 광고도 힌트 제한도 없다
    private static let off = ProcessInfo.processInfo.arguments.contains("-uiTestReset")
        && !ProcessInfo.processInfo.arguments.contains("-uiTestAds")
    /// UI 테스트(-uiTestAds): 힌트 제한은 켜되 광고 SDK는 시작하지 않는다
    private static let offline = ProcessInfo.processInfo.arguments.contains("-uiTestAds")

    /// 전면 광고는 판을 이만큼 끝낼 때마다, 그리고 이 시간(초) 이상 지났을 때만
    private static let gamesPerInterstitial = 2
    private static let interstitialGap: TimeInterval = 90

    /// SDK가 시작되어 광고를 요청해도 되는가
    @Published private(set) var ready = false
    /// 유럽 등: 개인정보 설정 화면으로 가는 길을 보여 줘야 하는가
    @Published private(set) var privacyOptionsRequired = false

    private var started = false
    private var interstitial: InterstitialAd?
    private var rewarded: RewardedAd?
    private var loadingInterstitial = false
    private var loadingRewarded = false
    private var finishedGames = 0
    private var lastInterstitial = Date.distantPast
    private var afterInterstitial: (() -> Void)?
    private var afterRewarded: ((Bool) -> Void)?
    private var earned = false

    /// 광고를 보여 주는 상태인가 (힌트 제한도 이 값을 따른다)
    var enabled: Bool { !Ads.off && !Store.shared.adsRemoved }

    // MARK: - 시작: 동의 → 추적 허용 묻기 → SDK

    func start() {
        guard enabled, !Ads.offline, !started else { return }
        started = true
        ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters()) { [weak self] _ in
            Task { @MainActor in
                ConsentForm.loadAndPresentIfRequired(from: nil) { _ in
                    Task { @MainActor in self?.consentSettled() }
                }
            }
        }
        // 지난 실행에서 이미 동의를 받았으면 기다리지 않는다
        consentSettled()
    }

    private func consentSettled() {
        let info = ConsentInformation.shared
        privacyOptionsRequired = info.privacyOptionsRequirementStatus == .required
        guard info.canRequestAds, !ready else { return }
        ATTrackingManager.requestTrackingAuthorization { [weak self] _ in
            Task { @MainActor in self?.begin() }
        }
    }

    private func begin() {
        guard !ready, enabled else { return }
        MobileAds.shared.start(completionHandler: nil)
        ready = true
        loadInterstitial()
        loadRewarded()
    }

    func showPrivacyOptions() {
        ConsentForm.presentPrivacyOptionsForm(from: nil) { _ in }
    }

    // MARK: - 전면 광고

    /// 한 판이 끝났다 (완성이든 시간 초과든)
    func gameFinished() {
        finishedGames += 1
    }

    /// 때가 됐으면 전면 광고를 보여 주고, 닫히면(또는 보여 줄 게 없으면 바로) `then`을 부른다
    func interstitialIfDue(then: @escaping () -> Void) {
        guard enabled, let ad = interstitial,
              finishedGames >= Ads.gamesPerInterstitial,
              Date().timeIntervalSince(lastInterstitial) >= Ads.interstitialGap else {
            then()
            return
        }
        interstitial = nil
        finishedGames = 0
        lastInterstitial = Date()
        afterInterstitial = then
        ad.present(from: nil)
    }

    private func loadInterstitial() {
        guard ready, enabled, interstitial == nil, !loadingInterstitial else { return }
        loadingInterstitial = true
        InterstitialAd.load(with: AdUnit.interstitial, request: Request()) { [weak self] ad, _ in
            Task { @MainActor in
                guard let self else { return }
                self.loadingInterstitial = false
                ad?.fullScreenContentDelegate = self
                self.interstitial = ad
            }
        }
    }

    // MARK: - 보상형 광고 (힌트)

    /// 보상형 광고를 보여 준다. 끝까지 봤으면 true.
    /// 광고가 준비되지 않았으면(오프라인 등) 막지 않고 true를 돌려준다.
    func showRewarded(then: @escaping (Bool) -> Void) {
        guard enabled, let ad = rewarded else {
            loadRewarded()
            then(true)
            return
        }
        rewarded = nil
        earned = false
        afterRewarded = then
        ad.present(from: nil) { [weak self] in
            Task { @MainActor in self?.earned = true }
        }
    }

    private func loadRewarded() {
        guard ready, enabled, rewarded == nil, !loadingRewarded else { return }
        loadingRewarded = true
        RewardedAd.load(with: AdUnit.rewarded, request: Request()) { [weak self] ad, _ in
            Task { @MainActor in
                guard let self else { return }
                self.loadingRewarded = false
                ad?.fullScreenContentDelegate = self
                self.rewarded = ad
            }
        }
    }

    // MARK: - FullScreenContentDelegate

    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        closed(failedToShow: false)
    }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        closed(failedToShow: true)
    }

    private func closed(failedToShow: Bool) {
        if let then = afterInterstitial {
            afterInterstitial = nil
            then()
        }
        if let then = afterRewarded {
            afterRewarded = nil
            // 보상 알림이 닫힘보다 한 박자 늦게 올 수 있어 다음 틱에 확인한다
            Task { @MainActor in then(failedToShow || self.earned) }
        }
        loadInterstitial()
        loadRewarded()
    }
}

// MARK: - 배너

/// 게임 화면 아래 배너 자리. 광고가 꺼져 있으면 자리를 차지하지 않는다.
struct BannerSlot: View {
    @ObservedObject private var ads = Ads.shared
    @ObservedObject private var store = Store.shared

    var body: some View {
        if ads.ready, !store.adsRemoved {
            // 적응형 배너: 화면 폭에 맞춰 높이를 정한다 (기기마다 50~150pt)
            let width = BannerSlot.screenWidth
            let size = largeAnchoredAdaptiveBanner(width: width)
            VStack(spacing: 0) {
                Rectangle().fill(Theme.rule).frame(height: 1)
                BannerRepresentable(adSize: size)
                    .frame(width: size.size.width, height: size.size.height)
                    .frame(maxWidth: .infinity)
            }
            .background(Theme.sheet)
        }
    }

    private static var screenWidth: CGFloat {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene?.keyWindow ?? scene?.windows.first
        let bounds = window?.bounds ?? scene?.screen.bounds ?? CGRect(x: 0, y: 0, width: 375, height: 0)
        let insets = window?.safeAreaInsets ?? .zero
        return bounds.width - insets.left - insets.right
    }
}

private struct BannerRepresentable: UIViewRepresentable {
    let adSize: AdSize

    func makeUIView(context: Context) -> BannerView {
        let view = BannerView(adSize: adSize)
        view.adUnitID = AdUnit.banner
        view.rootViewController = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
        view.load(Request())
        return view
    }

    func updateUIView(_ view: BannerView, context: Context) {}
}
