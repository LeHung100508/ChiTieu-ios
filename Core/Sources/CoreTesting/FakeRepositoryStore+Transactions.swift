//
//  FakeRepositoryStore+Transactions.swift
//  Core
//
//  Created by Le Hung on 19/12/26.
//

import Data
import Foundation
import Model

extension FakeRepositoryStore {
    public func fetchTransactions(from startDate: Date, to endDate: Date) -> [Transaction] {
        transactions
            .compactMap { stored -> Transaction? in
                guard stored.deletedAt == nil,
                    stored.transaction.occurredAt >= startDate,
                    stored.transaction.occurredAt < endDate
                else { return nil }
                return stored.transaction
            }
            .sorted { lhs, rhs in
                if lhs.occurredAt != rhs.occurredAt { return lhs.occurredAt > rhs.occurredAt }
                return lhs.createdAt > rhs.createdAt
            }
    }

    public func observeTransactions(from startDate: Date, to endDate: Date) -> AsyncStream<[Transaction]> {
        observe { [weak self] in
            await self?.fetchTransactions(from: startDate, to: endDate) ?? []
        }
    }

    public func fetchCategoryTotals(
        type: TransactionType,
        from startDate: Date,
        to endDate: Date
    ) -> [CategoryTotal] {
        var directTotals: [UUID: Int64] = [:]
        for stored in transactions {
            let transaction = stored.transaction
            guard stored.deletedAt == nil,
                transaction.type == type,
                transaction.occurredAt >= startDate,
                transaction.occurredAt < endDate,
                let categoryId = transaction.categoryId
            else { continue }
            directTotals[categoryId, default: 0] += transaction.amount.amount
        }

        let parentMap = Dictionary(
            uniqueKeysWithValues: categories.compactMap { category -> (UUID, UUID)? in
                guard let parentId = category.parentId, parentId != category.id else { return nil }
                return (category.id, parentId)
            }
        )

        var rolledUpTotals = directTotals
        for (categoryId, directAmount) in directTotals {
            if let parentId = parentMap[categoryId] {
                rolledUpTotals[parentId, default: 0] += directAmount
            }
        }

        return
            rolledUpTotals
            .map { categoryId, totalAmount in
                CategoryTotal(
                    categoryId: categoryId,
                    directTotal: Money(directTotals[categoryId] ?? 0),
                    total: Money(totalAmount)
                )
            }
            .sorted { lhs, rhs in
                if lhs.total != rhs.total { return lhs.total > rhs.total }
                return lhs.categoryId.uuidString < rhs.categoryId.uuidString
            }
    }

    public func observeCategoryTotals(
        type: TransactionType,
        from startDate: Date,
        to endDate: Date
    ) -> AsyncStream<[CategoryTotal]> {
        observe { [weak self] in
            await self?.fetchCategoryTotals(type: type, from: startDate, to: endDate) ?? []
        }
    }

    @discardableResult
    public func upsertTransaction(_ transaction: Transaction) throws -> UUID {
        try validateTransactionReferences(transaction)
        if let index = transactions.firstIndex(where: { $0.transaction.id == transaction.id }) {
            transactions[index].transaction = transaction
        } else {
            transactions.append(StoredTransaction(transaction: transaction, deletedAt: nil))
        }
        notifyChange()
        return transaction.id
    }

    public func softDeleteTransaction(id: UUID, at deletedAt: Date) throws {
        guard let index = transactions.firstIndex(where: { $0.transaction.id == id }) else {
            throw RepositoryError.transactionNotFound(id)
        }
        transactions[index].deletedAt = deletedAt
        notifyChange()
    }

    public func restoreTransaction(id: UUID) throws {
        guard let index = transactions.firstIndex(where: { $0.transaction.id == id }) else {
            throw RepositoryError.transactionNotFound(id)
        }
        transactions[index].deletedAt = nil
        notifyChange()
    }

    func calculateBalanceDeltas() -> [UUID: Int64] {
        var deltas: [UUID: Int64] = [:]
        for stored in transactions where stored.deletedAt == nil {
            let transaction = stored.transaction
            switch transaction.type {
            case .income:
                deltas[transaction.walletId, default: 0] += transaction.amount.amount
            case .expense:
                deltas[transaction.walletId, default: 0] -= transaction.amount.amount
            case .transfer:
                deltas[transaction.walletId, default: 0] -= transaction.amount.amount
                if let toWalletId = transaction.toWalletId {
                    deltas[toWalletId, default: 0] += transaction.amount.amount
                }
            }
        }
        return deltas
    }

    private func validateTransactionReferences(_ transaction: Transaction) throws {
        guard wallets.contains(where: { $0.wallet.id == transaction.walletId }) else {
            throw RepositoryError.walletNotFound(transaction.walletId)
        }
        if let toWalletId = transaction.toWalletId {
            guard wallets.contains(where: { $0.wallet.id == toWalletId }) else {
                throw RepositoryError.walletNotFound(toWalletId)
            }
        }
        if let categoryId = transaction.categoryId {
            guard categories.contains(where: { $0.id == categoryId }) else {
                throw RepositoryError.categoryNotFound(categoryId)
            }
        }
    }
}
