//
//  FakeRepositoryStore.swift
//  Core
//
//  Created by Le Hung on 19/12/26.
//

import Data
import Foundation
import Model

private typealias DomainCategory = Model.Category

/// Kho lưu trữ giả trong bộ nhớ (RAM) dùng chung cho 3 Fake Repository trong unit test và Preview.
public actor FakeRepositoryStore {
    struct StoredWallet: Sendable {
        var wallet: Wallet
        let createdOrder: Int
    }

    struct StoredTransaction: Sendable {
        var transaction: Transaction
        var deletedAt: Date?
    }

    var wallets: [StoredWallet]
    var nextWalletOrder: Int
    var categories: [Model.Category]
    var transactions: [StoredTransaction]
    private var changeListeners: [UUID: AsyncStream<Void>.Continuation] = [:]

    public init(
        wallets: [Wallet] = [],
        categories: [Model.Category] = [],
        transactions: [Transaction] = []
    ) {
        self.wallets = wallets.enumerated().map { index, wallet in
            StoredWallet(wallet: wallet, createdOrder: index)
        }
        self.nextWalletOrder = wallets.count
        self.categories = categories
        self.transactions = transactions.map { StoredTransaction(transaction: $0, deletedAt: nil) }
    }

    // MARK: - Wallet

    public func fetchWallets(includeArchived: Bool) -> [WalletWithBalance] {
        let deltas = calculateBalanceDeltas()
        return
            wallets
            .filter { includeArchived || !$0.wallet.isArchived }
            .sorted { lhs, rhs in
                if lhs.createdOrder != rhs.createdOrder {
                    return lhs.createdOrder < rhs.createdOrder
                }
                return lhs.wallet.name < rhs.wallet.name
            }
            .map { stored in
                let total = stored.wallet.initialBalance.amount + (deltas[stored.wallet.id] ?? 0)
                return WalletWithBalance(wallet: stored.wallet, balance: Money(total))
            }
    }

    public func observeWallets(includeArchived: Bool) -> AsyncStream<[WalletWithBalance]> {
        observe { [weak self] in
            await self?.fetchWallets(includeArchived: includeArchived) ?? []
        }
    }

    @discardableResult
    public func upsertWallet(_ wallet: Wallet) throws -> UUID {
        try RepositoryRules.validateUniqueWalletAliases(for: wallet, existingWallets: wallets.map(\.wallet))
        if let index = wallets.firstIndex(where: { $0.wallet.id == wallet.id }) {
            // Cập nhật tại chỗ để giữ nguyên thứ tự tạo (`createdOrder`) giống bản SwiftData thật.
            wallets[index].wallet = wallet
        } else {
            wallets.append(StoredWallet(wallet: wallet, createdOrder: nextWalletOrder))
            nextWalletOrder += 1
        }
        notifyChange()
        return wallet.id
    }

    public func setArchived(_ isArchived: Bool, walletId: UUID) throws {
        guard let index = wallets.firstIndex(where: { $0.wallet.id == walletId }) else {
            throw RepositoryError.walletNotFound(walletId)
        }
        let current = wallets[index].wallet
        wallets[index].wallet = try Wallet(
            id: current.id,
            name: current.name,
            initialBalance: current.initialBalance,
            icon: current.icon,
            color: current.color,
            aliases: current.aliases,
            isArchived: isArchived
        )
        notifyChange()
    }

    // MARK: - Category

    public func fetchCategoryTree(type: CategoryType?, includeHidden: Bool) -> [CategoryNode] {
        let filtered =
            categories
            .filter { category in
                let matchesType = type == nil || category.type == type
                let matchesVisibility = includeHidden || !category.isHidden
                return matchesType && matchesVisibility
            }
            .sorted { lhs, rhs in
                if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
                return lhs.name < rhs.name
            }

        var roots: [DomainCategory] = []
        var childrenByParent: [UUID: [DomainCategory]] = [:]
        for category in filtered {
            if let parentId = category.parentId {
                childrenByParent[parentId, default: []].append(category)
            } else {
                roots.append(category)
            }
        }
        return roots.map { root in
            CategoryNode(category: root, children: childrenByParent[root.id] ?? [])
        }
    }

    public func observeCategoryTree(type: CategoryType?, includeHidden: Bool) -> AsyncStream<[CategoryNode]> {
        observe { [weak self] in
            await self?.fetchCategoryTree(type: type, includeHidden: includeHidden) ?? []
        }
    }

    @discardableResult
    public func upsertCategory(_ category: Model.Category) throws -> UUID {
        let parent = category.parentId.flatMap { parentId in
            categories.first { $0.id == parentId }
        }
        try RepositoryRules.validateCategoryParent(for: category, parent: parent)

        if let index = categories.firstIndex(where: { $0.id == category.id }) {
            let existing = categories[index]
            try RepositoryRules.validateCategoryTypeImmutable(
                existingType: existing.type,
                updatedType: category.type,
                categoryId: category.id
            )
            categories[index] = category
        } else {
            categories.append(category)
        }

        notifyChange()
        return category.id
    }

    public func setHidden(_ isHidden: Bool, categoryId: UUID) throws {
        guard let index = categories.firstIndex(where: { $0.id == categoryId }) else {
            throw RepositoryError.categoryNotFound(categoryId)
        }
        let current = categories[index]
        categories[index] = try DomainCategory(
            id: current.id,
            name: current.name,
            type: current.type,
            parentId: current.parentId,
            icon: current.icon,
            color: current.color,
            isHidden: isHidden,
            sortOrder: current.sortOrder,
            seedKey: current.seedKey
        )
        notifyChange()
    }

    public func deleteCategory(id: UUID) throws {
        guard let index = categories.firstIndex(where: { $0.id == id }) else {
            throw RepositoryError.categoryNotFound(id)
        }
        try RepositoryRules.validateCategoryDeletion(
            categoryId: id,
            hasChildren: hasChildren(categoryId: id),
            hasTransactions: hasAnyTransaction(categoryId: id)
        )
        categories.remove(at: index)
        notifyChange()
    }

    // MARK: - Internal stream & validation helpers

    func observe<Value: Sendable>(
        fetch: @escaping @Sendable () async -> Value
    ) -> AsyncStream<Value> {
        let token = UUID()
        let (triggerStream, triggerContinuation) = AsyncStream<Void>.makeStream(
            bufferingPolicy: .bufferingNewest(1)
        )
        changeListeners[token] = triggerContinuation
        triggerContinuation.yield(())

        return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let consumerTask = Task {
                for await _ in triggerStream {
                    guard !Task.isCancelled else { break }
                    let snapshot = await fetch()
                    continuation.yield(snapshot)
                }
            }

            continuation.onTermination = { [weak self] _ in
                triggerContinuation.finish()
                consumerTask.cancel()
                guard let self else { return }
                Task {
                    await self.removeListener(id: token)
                }
            }
        }
    }

    func notifyChange() {
        for continuation in changeListeners.values {
            continuation.yield(())
        }
    }

    private func removeListener(id: UUID) {
        changeListeners.removeValue(forKey: id)
    }

    private func hasChildren(categoryId: UUID) -> Bool {
        categories.contains { $0.parentId == categoryId }
    }

    private func hasAnyTransaction(categoryId: UUID) -> Bool {
        transactions.contains { $0.transaction.categoryId == categoryId }
    }
}
