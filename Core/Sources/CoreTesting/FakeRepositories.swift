//
//  FakeRepositories.swift
//  Core
//
//  Created by Le Hung on 19/12/26.
//

import Data
import Foundation
import Model

/// Fake `WalletRepository` dùng trong unit test và `#Preview` (không cần `ModelContainer`).
public struct FakeWalletRepository: WalletRepository {
    public let store: FakeRepositoryStore

    public init(store: FakeRepositoryStore = FakeRepositoryStore()) {
        self.store = store
    }

    public func fetchWallets(includeArchived: Bool) async throws -> [WalletWithBalance] {
        await store.fetchWallets(includeArchived: includeArchived)
    }

    public func observeWallets(includeArchived: Bool) async -> AsyncStream<[WalletWithBalance]> {
        await store.observeWallets(includeArchived: includeArchived)
    }

    @discardableResult
    public func upsertWallet(_ wallet: Wallet) async throws -> UUID {
        try await store.upsertWallet(wallet)
    }

    public func setArchived(_ isArchived: Bool, walletId: UUID) async throws {
        try await store.setArchived(isArchived, walletId: walletId)
    }
}

/// Fake `CategoryRepository` dùng trong unit test và `#Preview`.
public struct FakeCategoryRepository: CategoryRepository {
    public let store: FakeRepositoryStore

    public init(store: FakeRepositoryStore = FakeRepositoryStore()) {
        self.store = store
    }

    public func fetchCategoryTree(type: CategoryType?, includeHidden: Bool) async throws -> [CategoryNode] {
        await store.fetchCategoryTree(type: type, includeHidden: includeHidden)
    }

    public func observeCategoryTree(type: CategoryType?, includeHidden: Bool) async -> AsyncStream<[CategoryNode]> {
        await store.observeCategoryTree(type: type, includeHidden: includeHidden)
    }

    @discardableResult
    public func upsertCategory(_ category: Model.Category) async throws -> UUID {
        try await store.upsertCategory(category)
    }

    public func setHidden(_ isHidden: Bool, categoryId: UUID) async throws {
        try await store.setHidden(isHidden, categoryId: categoryId)
    }

    public func deleteCategory(id: UUID) async throws {
        try await store.deleteCategory(id: id)
    }
}

/// Fake `TransactionRepository` dùng trong unit test và `#Preview`.
public struct FakeTransactionRepository: TransactionRepository {
    public let store: FakeRepositoryStore

    public init(store: FakeRepositoryStore = FakeRepositoryStore()) {
        self.store = store
    }

    public func fetchTransactions(from startDate: Date, to endDate: Date) async throws -> [Transaction] {
        await store.fetchTransactions(from: startDate, to: endDate)
    }

    public func observeTransactions(from startDate: Date, to endDate: Date) async -> AsyncStream<[Transaction]> {
        await store.observeTransactions(from: startDate, to: endDate)
    }

    public func fetchCategoryTotals(
        type: TransactionType,
        from startDate: Date,
        to endDate: Date
    ) async throws -> [CategoryTotal] {
        await store.fetchCategoryTotals(type: type, from: startDate, to: endDate)
    }

    public func observeCategoryTotals(
        type: TransactionType,
        from startDate: Date,
        to endDate: Date
    ) async -> AsyncStream<[CategoryTotal]> {
        await store.observeCategoryTotals(type: type, from: startDate, to: endDate)
    }

    @discardableResult
    public func upsertTransaction(_ transaction: Transaction) async throws -> UUID {
        try await store.upsertTransaction(transaction)
    }

    public func softDeleteTransaction(id: UUID, at deletedAt: Date) async throws {
        try await store.softDeleteTransaction(id: id, at: deletedAt)
    }

    public func restoreTransaction(id: UUID) async throws {
        try await store.restoreTransaction(id: id)
    }
}

extension AppRepositories {
    /// Tạo nhanh trọn bộ Fake Repository + `DefaultWalletManager` dùng chung bộ nhớ cho unit test và `#Preview`.
    public static func makeFake(
        wallets: [Wallet] = [],
        categories: [Model.Category] = [],
        transactions: [Transaction] = [],
        preferences: UserPreferences = .default
    ) -> AppRepositories {
        let store = FakeRepositoryStore(
            wallets: wallets,
            categories: categories,
            transactions: transactions
        )
        return AppRepositories(
            wallets: FakeWalletRepository(store: store),
            categories: FakeCategoryRepository(store: store),
            transactions: FakeTransactionRepository(store: store),
            preferences: FakeUserPreferencesRepository(initial: preferences)
        )
    }
}
