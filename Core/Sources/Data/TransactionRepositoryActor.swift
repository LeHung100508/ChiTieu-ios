//
//  TransactionRepositoryActor.swift
//  Core
//
//  Created by Le Hung on 19/12/26.
//

import Foundation
import Model
import SwiftData

/// Cài đặt `TransactionRepository` bằng `@ModelActor`, hỗ trợ xóa mềm và hoàn tác.
@ModelActor
public actor SwiftDataTransactionRepository: TransactionRepository {
    public func fetchTransactions(from startDate: Date, to endDate: Date) throws -> [Transaction] {
        try DataQueries.fetchTransactions(from: startDate, to: endDate, in: modelContext)
    }

    public func observeTransactions(from startDate: Date, to endDate: Date) -> AsyncStream<[Transaction]> {
        observeContainerChanges(container: modelContainer) {
            try await self.fetchTransactions(from: startDate, to: endDate)
        }
    }

    public func fetchCategoryTotals(
        type: TransactionType,
        from startDate: Date,
        to endDate: Date
    ) throws -> [CategoryTotal] {
        try DataQueries.fetchCategoryTotals(type: type, from: startDate, to: endDate, in: modelContext)
    }

    public func observeCategoryTotals(
        type: TransactionType,
        from startDate: Date,
        to endDate: Date
    ) -> AsyncStream<[CategoryTotal]> {
        observeContainerChanges(container: modelContainer) {
            try await self.fetchCategoryTotals(type: type, from: startDate, to: endDate)
        }
    }

    @discardableResult
    public func upsertTransaction(_ transaction: Transaction) throws -> UUID {
        let walletEntity = try fetchWalletEntity(id: transaction.walletId)
        let toWalletEntity: WalletEntity? =
            if let toWalletId = transaction.toWalletId {
                try fetchWalletEntity(id: toWalletId)
            } else {
                nil
            }
        let categoryEntity: CategoryEntity? =
            if let categoryId = transaction.categoryId {
                try fetchCategoryEntity(id: categoryId)
            } else {
                nil
            }

        let transactionId = transaction.id
        let descriptor = FetchDescriptor<TransactionEntity>(predicate: #Predicate { $0.id == transactionId })
        if let existing = try modelContext.fetch(descriptor).first {
            existing.typeRawValue = transaction.type.rawValue
            existing.amount = transaction.amount.amount
            existing.occurredAt = transaction.occurredAt
            existing.note = transaction.note
            existing.rawInput = transaction.rawInput
            existing.sourceRawValue = transaction.source.rawValue
            existing.updatedAt = transaction.updatedAt
            existing.wallet = walletEntity
            existing.toWallet = toWalletEntity
            existing.category = categoryEntity
        } else {
            let entity = TransactionEntity(
                from: transaction,
                wallet: walletEntity,
                toWallet: toWalletEntity,
                category: categoryEntity
            )
            modelContext.insert(entity)
        }

        try modelContext.save()
        return transaction.id
    }

    public func softDeleteTransaction(id: UUID, at deletedAt: Date) throws {
        let existing = try fetchTransactionEntity(id: id)
        existing.deletedAt = deletedAt
        try modelContext.save()
    }

    public func restoreTransaction(id: UUID) throws {
        let existing = try fetchTransactionEntity(id: id)
        existing.deletedAt = nil
        try modelContext.save()
    }

    private func fetchWalletEntity(id: UUID) throws -> WalletEntity {
        let descriptor = FetchDescriptor<WalletEntity>(predicate: #Predicate { $0.id == id })
        guard let entity = try modelContext.fetch(descriptor).first else {
            throw RepositoryError.walletNotFound(id)
        }
        return entity
    }

    private func fetchCategoryEntity(id: UUID) throws -> CategoryEntity {
        let descriptor = FetchDescriptor<CategoryEntity>(predicate: #Predicate { $0.id == id })
        guard let entity = try modelContext.fetch(descriptor).first else {
            throw RepositoryError.categoryNotFound(id)
        }
        return entity
    }

    private func fetchTransactionEntity(id: UUID) throws -> TransactionEntity {
        let descriptor = FetchDescriptor<TransactionEntity>(predicate: #Predicate { $0.id == id })
        guard let entity = try modelContext.fetch(descriptor).first else {
            throw RepositoryError.transactionNotFound(id)
        }
        return entity
    }
}
