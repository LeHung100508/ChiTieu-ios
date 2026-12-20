//
//  WalletRepositoryActor.swift
//  Core
//
//  Created by Le Hung on 19/12/26.
//

import Foundation
import Model
import SwiftData

/// Cài đặt `WalletRepository` bằng `@ModelActor` (mọi truy vấn chạy trên executor nền, không chạm `MainActor`).
@ModelActor
public actor SwiftDataWalletRepository: WalletRepository {
    public func fetchWallets(includeArchived: Bool) throws -> [WalletWithBalance] {
        try DataQueries.fetchWalletsWithBalance(includeArchived: includeArchived, in: modelContext)
    }

    public func observeWallets(includeArchived: Bool) -> AsyncStream<[WalletWithBalance]> {
        observeContainerChanges(container: modelContainer) {
            try await self.fetchWallets(includeArchived: includeArchived)
        }
    }

    @discardableResult
    public func upsertWallet(_ wallet: Wallet) throws -> UUID {
        try validateUniqueAliases(for: wallet)

        let walletId = wallet.id
        let descriptor = FetchDescriptor<WalletEntity>(predicate: #Predicate { $0.id == walletId })
        if let existing = try modelContext.fetch(descriptor).first {
            // Cập nhật từng thuộc tính tại chỗ để giữ nguyên `createdAt` và thứ tự ví (ghi chú 5a).
            existing.name = wallet.name
            existing.initialBalance = wallet.initialBalance.amount
            existing.icon = wallet.icon
            existing.color = wallet.color
            existing.aliases = wallet.aliases
            existing.isArchived = wallet.isArchived
        } else {
            modelContext.insert(WalletEntity(from: wallet))
        }

        try modelContext.save()
        return wallet.id
    }

    public func setArchived(_ isArchived: Bool, walletId: UUID) throws {
        let descriptor = FetchDescriptor<WalletEntity>(predicate: #Predicate { $0.id == walletId })
        guard let existing = try modelContext.fetch(descriptor).first else {
            throw RepositoryError.walletNotFound(walletId)
        }
        existing.isArchived = isArchived
        try modelContext.save()
    }

    /// Chặn bí danh trùng trong cùng một ví, trùng với bí danh ví khác, hoặc trùng tên ví khác.
    private func validateUniqueAliases(for wallet: Wallet) throws {
        let allEntities = try modelContext.fetch(FetchDescriptor<WalletEntity>())
        let existingWallets = allEntities.compactMap { try? $0.toDomain() }
        try RepositoryRules.validateUniqueWalletAliases(for: wallet, existingWallets: existingWallets)
    }
}
