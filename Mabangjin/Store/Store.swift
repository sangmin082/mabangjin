import StoreKit
import SwiftUI

/// 인앱결제 — "광고 제거" 하나 (비소모성, 한 번 사면 계속)
@MainActor
final class Store: ObservableObject {
    static let shared = Store()
    static let removeAdsID = "com.mabangjin.game.removeads"
    private static let ownedKey = "store.adsRemoved"

    /// 광고 제거를 샀는가. 마지막으로 확인한 값을 저장해 두어 오프라인에서도 유지한다.
    @Published private(set) var adsRemoved = UserDefaults.standard.bool(forKey: ownedKey)
    @Published private(set) var product: Product?
    @Published private(set) var busy = false
    @Published var purchaseFailed = false
    @Published var nothingToRestore = false

    private var updates: Task<Void, Never>?

    /// 앱이 뜰 때 한 번: 구매 내역을 확인하고 상품 정보를 받아 온다
    func start() {
        // UI 테스트는 스토어에 접속하지 않는다 (가격 표시가 시뮬레이터 지역을 따라가지 않게)
        guard updates == nil, !ProcessInfo.processInfo.arguments.contains("-uiTestReset") else { return }
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case let .verified(transaction) = result { await transaction.finish() }
                await self?.refresh()
            }
        }
        Task {
            await refresh()
            await loadProduct()
        }
    }

    private func loadProduct() async {
        if product == nil {
            product = try? await Product.products(for: [Store.removeAdsID]).first
        }
    }

    private func refresh() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case let .verified(transaction) = result,
               transaction.productID == Store.removeAdsID, transaction.revocationDate == nil {
                owned = true
            }
        }
        setOwned(owned)
    }

    private func setOwned(_ owned: Bool) {
        UserDefaults.standard.set(owned, forKey: Store.ownedKey)
        if adsRemoved != owned { adsRemoved = owned }
    }

    func buy() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        await loadProduct()
        guard let product else {
            purchaseFailed = true
            return
        }
        do {
            switch try await product.purchase() {
            case let .success(.verified(transaction)):
                await transaction.finish()
                setOwned(true)
            case .success(.unverified):
                purchaseFailed = true
            case .pending, .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            purchaseFailed = true
        }
    }

    func restore() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        try? await AppStore.sync()
        await refresh()
        if !adsRemoved { nothingToRestore = true }
    }
}
