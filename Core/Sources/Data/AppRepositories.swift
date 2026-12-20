//
//  AppRepositories.swift
//  Core
//
//  Created by Le Hung on 19/12/26.
//

import Foundation
import SwiftData

#if canImport(SwiftUI)
    import SwiftUI
#endif

/// Gói gom các repository để truyền xuống cây View mà không dùng thư viện DI.
public struct AppRepositories: Sendable {
    public let wallets: any WalletRepository
    public let categories: any CategoryRepository
    public let transactions: any TransactionRepository

    public init(
        wallets: any WalletRepository,
        categories: any CategoryRepository,
        transactions: any TransactionRepository
    ) {
        self.wallets = wallets
        self.categories = categories
        self.transactions = transactions
    }

    /// Khởi tạo trọn bộ 3 repository dùng chung một `ModelContainer`.
    public init(modelContainer: ModelContainer) {
        self.wallets = SwiftDataWalletRepository(modelContainer: modelContainer)
        self.categories = SwiftDataCategoryRepository(modelContainer: modelContainer)
        self.transactions = SwiftDataTransactionRepository(modelContainer: modelContainer)
    }
}

#if canImport(SwiftUI)
    extension EnvironmentValues {
        // Mặc định là `nil` (`Sendable`) để #Preview không phải khởi tạo ModelContainer thật.
        @Entry public var repositories: AppRepositories?
    }
#endif
