//
//  DefaultWalletManager.swift
//  Core
//
//  Created by Le Hung on 20/12/26.
//

import Foundation
import Model

public enum DefaultWalletError: Error, Equatable, Sendable {
    case cannotArchiveLastActiveWallet
    case walletNotActive(UUID)
}

public struct DefaultWalletManager: Sendable {
    private let walletRepository: any WalletRepository
    private let preferencesRepository: any UserPreferencesRepository

    public init(
        walletRepository: any WalletRepository,
        preferencesRepository: any UserPreferencesRepository
    ) {
        self.walletRepository = walletRepository
        self.preferencesRepository = preferencesRepository
    }

    public static func resolveEffectiveDefaultWalletId(
        from activeWallets: [WalletWithBalance],
        storedDefaultId: UUID?
    ) -> UUID? {
        if let storedDefaultId, activeWallets.contains(where: { $0.wallet.id == storedDefaultId }) {
            return storedDefaultId
        }
        return activeWallets.first?.wallet.id
    }

    @discardableResult
    public func ensureDefaultWallet() async throws -> UUID? {
        let activeWallets = try await walletRepository.fetchWallets(includeArchived: false)
        let storedDefaultId = await preferencesRepository.fetchPreferences().defaultWalletId
        let effectiveId = Self.resolveEffectiveDefaultWalletId(
            from: activeWallets,
            storedDefaultId: storedDefaultId
        )
        if effectiveId != storedDefaultId {
            await preferencesRepository.setDefaultWalletId(effectiveId)
        }
        return effectiveId
    }

    public func setDefaultWallet(id: UUID) async throws {
        let activeWallets = try await walletRepository.fetchWallets(includeArchived: false)
        guard activeWallets.contains(where: { $0.wallet.id == id }) else {
            throw DefaultWalletError.walletNotActive(id)
        }
        await preferencesRepository.setDefaultWalletId(id)
    }

    public func archiveWallet(id: UUID) async throws {
        let allWallets = try await walletRepository.fetchWallets(includeArchived: true)
        guard let target = allWallets.first(where: { $0.wallet.id == id }) else {
            throw RepositoryError.walletNotFound(id)
        }
        guard !target.wallet.isArchived else { return }

        let activeWallets = allWallets.filter { !$0.wallet.isArchived }
        guard activeWallets.count > 1 else {
            throw DefaultWalletError.cannotArchiveLastActiveWallet
        }

        try await walletRepository.setArchived(true, walletId: id)
        _ = try await ensureDefaultWallet()
    }

    public func unarchiveWallet(id: UUID) async throws {
        try await walletRepository.setArchived(false, walletId: id)
        _ = try await ensureDefaultWallet()
    }

    @discardableResult
    public func upsertWallet(_ wallet: Wallet, setAsDefault: Bool = false) async throws -> UUID {
        if wallet.isArchived {
            let allWallets = try await walletRepository.fetchWallets(includeArchived: true)
            let isArchivingExistingActive = allWallets.contains {
                $0.wallet.id == wallet.id && !$0.wallet.isArchived
            }
            if isArchivingExistingActive {
                let activeCount = allWallets.filter { !$0.wallet.isArchived }.count
                guard activeCount > 1 else {
                    throw DefaultWalletError.cannotArchiveLastActiveWallet
                }
            }
        }

        let walletId = try await walletRepository.upsertWallet(wallet)
        if setAsDefault && !wallet.isArchived {
            await preferencesRepository.setDefaultWalletId(walletId)
        } else {
            _ = try await ensureDefaultWallet()
        }
        return walletId
    }
}
