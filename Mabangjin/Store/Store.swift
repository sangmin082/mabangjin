import StoreKit
import SwiftUI

/// 인앱결제: "광고 제거"(비소모성, 한 번 사면 계속)와 "힌트 묶음"(소모성, 살 때마다 힌트 20개)
@MainActor
final class Store: ObservableObject {
    static let shared = Store()
    static let removeAdsID = "com.mabangjin.game.removeads"
    private static let ownedKey = "store.adsRemoved"
    static let hintPackID = "com.mabangjin.game.hints20"
    static let hintPackAmount = 20
    /// 이미 힌트를 넣어 준 거래 (같은 거래를 두 번 넣지 않게)
    private static let creditedKey = "store.creditedTransactions"

    /// 광고 제거를 샀는가. 마지막으로 확인한 값을 저장해 두어 오프라인에서도 유지한다.
    @Published private(set) var adsRemoved = UserDefaults.standard.bool(forKey: ownedKey)
    @Published private(set) var product: Product?
    @Published private(set) var hintPack: Product?
    /// 힌트 묶음을 사서 힌트가 늘 때마다 오른다 (화면이 힌트 수를 다시 읽는다)
    @Published private(set) var hintsAdded = 0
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
                if case let .verified(transaction) = result {
                    await self?.credit(transaction)
                    await transaction.finish()
                }
                await self?.refresh()
            }
        }
        Task {
            // 앱이 꺼진 사이에 끝난 힌트 묶음 결제
            for await result in StoreKit.Transaction.unfinished {
                if case let .verified(transaction) = result {
                    credit(transaction)
                    await transaction.finish()
                }
            }
            await refresh()
            await loadProduct()
        }
    }

    private func loadProduct() async {
        guard product == nil || hintPack == nil else { return }
        let products = (try? await Product.products(for: [Store.removeAdsID, Store.hintPackID])) ?? []
        product = products.first { $0.id == Store.removeAdsID } ?? product
        hintPack = products.first { $0.id == Store.hintPackID } ?? hintPack
    }

    /// 힌트 묶음 거래면 힌트를 넣는다 (한 거래에 한 번)
    private func credit(_ transaction: StoreKit.Transaction) {
        guard transaction.productID == Store.hintPackID, transaction.revocationDate == nil else { return }
        var credited = Set(UserDefaults.standard.array(forKey: Store.creditedKey) as? [String] ?? [])
        let id = String(transaction.id)
        guard !credited.contains(id) else { return }
        credited.insert(id)
        UserDefaults.standard.set(Array(credited), forKey: Store.creditedKey)
        HintBank.credits += Store.hintPackAmount * max(1, transaction.purchasedQuantity)
        hintsAdded += 1
    }

    /// 힌트 묶음을 산다
    func buyHints() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        await loadProduct()
        guard let hintPack else {
            purchaseFailed = true
            return
        }
        do {
            switch try await hintPack.purchase() {
            case let .success(.verified(transaction)):
                credit(transaction)
                await transaction.finish()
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
