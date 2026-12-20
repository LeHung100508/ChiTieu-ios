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
    public let preferences: any UserPreferencesRepository
    public let defaultWalletManager: DefaultWalletManager

    public init(
        wallets: any WalletRepository,
        categories: any CategoryRepository,
        transactions: any TransactionRepository,
        preferences: any UserPreferencesRepository
    ) {
        self.wallets = wallets
        self.categories = categories
        self.transactions = transactions
        self.preferences = preferences
        self.defaultWalletManager = DefaultWalletManager(
            walletRepository: wallets,
            preferencesRepository: preferences
        )
    }

    /// Khởi tạo trọn bộ repository dùng chung một `ModelContainer` và kho cấu hình App Group.
    public init(
        modelContainer: ModelContainer,
        preferences: any UserPreferencesRepository = UserDefaultsPreferencesRepository()
    ) {
        let wallets = SwiftDataWalletRepository(modelContainer: modelContainer)
        self.wallets = wallets
        self.categories = SwiftDataCategoryRepository(modelContainer: modelContainer)
        self.transactions = SwiftDataTransactionRepository(modelContainer: modelContainer)
        self.preferences = preferences
        self.defaultWalletManager = DefaultWalletManager(
            walletRepository: wallets,
            preferencesRepository: preferences
        )
    }
}

#if canImport(SwiftUI)
    extension EnvironmentValues {
        // Mặc định là `nil` (`Sendable`) để #Preview không phải khởi tạo ModelContainer thật.
        @Entry public var repositories: AppRepositories?
    }
#endif
