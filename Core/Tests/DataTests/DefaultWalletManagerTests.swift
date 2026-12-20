//
//  DefaultWalletManagerTests.swift
//  Core
//
//  Created by Le Hung on 20/12/26.
//

import Data
import Foundation
import Model
import SwiftData
import Testing

@Suite("DefaultWalletManager")
struct DefaultWalletManagerTests {
    private struct Fixture {
        let repositories: AppRepositories
        let suiteName: String
    }

    private func makeFixture() throws -> Fixture {
        let container = try PersistenceContainer.makeInMemoryContainer()
        let suiteName = "hung.lct.chitieu.tests.defaultWallet.\(UUID().uuidString)"
        let preferences = UserDefaultsPreferencesRepository(suiteName: suiteName)
        let repositories = AppRepositories(modelContainer: container, preferences: preferences)
        return Fixture(repositories: repositories, suiteName: suiteName)
    }

    @Test func firstWalletBecomesDefaultAndEnsureRepairsInvalidStoredId() async throws {
        let fixture = try makeFixture()
        defer { UserDefaults(suiteName: fixture.suiteName)?.removePersistentDomain(forName: fixture.suiteName) }

        let manager = fixture.repositories.defaultWalletManager
        #expect(try await manager.ensureDefaultWallet() == nil)

        let cash = try Wallet(name: "Tiền mặt", icon: "banknote", color: "#1E7A4E")
        let cashId = try await manager.upsertWallet(cash)
        #expect(await fixture.repositories.preferences.fetchPreferences().defaultWalletId == cashId)

        // Ghi một UUID không tồn tại vào cấu hình -> ensureDefaultWallet phải tự sửa về ví hoạt động đầu tiên.
        await fixture.repositories.preferences.setDefaultWalletId(UUID())
        let repairedId = try await manager.ensureDefaultWallet()
        #expect(repairedId == cashId)
        #expect(await fixture.repositories.preferences.fetchPreferences().defaultWalletId == cashId)

        try await Task.sleep(for: .milliseconds(5))
        let bank = try Wallet(name: "Vietcombank", icon: "building.columns", color: "#2563EB")
        let bankId = try await manager.upsertWallet(bank)
        try await manager.setDefaultWallet(id: bankId)
        #expect(await fixture.repositories.preferences.fetchPreferences().defaultWalletId == bankId)
    }

    @Test func archivingDefaultWalletTransfersDefaultToAnotherActiveWallet() async throws {
        let fixture = try makeFixture()
        defer { UserDefaults(suiteName: fixture.suiteName)?.removePersistentDomain(forName: fixture.suiteName) }

        let manager = fixture.repositories.defaultWalletManager
        let cash = try Wallet(name: "Tiền mặt", icon: "banknote", color: "#1E7A4E")
        let bank = try Wallet(name: "MBBank", icon: "building.columns", color: "#2563EB")

        _ = try await manager.upsertWallet(cash, setAsDefault: true)
        try await Task.sleep(for: .milliseconds(5))
        _ = try await manager.upsertWallet(bank)

        try await manager.archiveWallet(id: cash.id)

        let activeWallets = try await fixture.repositories.wallets.fetchWallets()
        #expect(activeWallets.map(\.wallet.id) == [bank.id])
        #expect(await fixture.repositories.preferences.fetchPreferences().defaultWalletId == bank.id)
    }

    @Test func cannotArchiveLastActiveWallet() async throws {
        let fixture = try makeFixture()
        defer { UserDefaults(suiteName: fixture.suiteName)?.removePersistentDomain(forName: fixture.suiteName) }

        let manager = fixture.repositories.defaultWalletManager
        let onlyWallet = try Wallet(name: "Tiền mặt", icon: "banknote", color: "#1E7A4E")
        _ = try await manager.upsertWallet(onlyWallet)

        await #expect(throws: DefaultWalletError.cannotArchiveLastActiveWallet) {
            try await manager.archiveWallet(id: onlyWallet.id)
        }

        // Gọi upsertWallet với isArchived = true trên ví hoạt động duy nhất cũng phải bị chặn.
        let archivedAttempt = try Wallet(
            id: onlyWallet.id,
            name: onlyWallet.name,
            initialBalance: onlyWallet.initialBalance,
            icon: onlyWallet.icon,
            color: onlyWallet.color,
            aliases: onlyWallet.aliases,
            isArchived: true
        )
        await #expect(throws: DefaultWalletError.cannotArchiveLastActiveWallet) {
            _ = try await manager.upsertWallet(archivedAttempt)
        }

        let activeWallets = try await fixture.repositories.wallets.fetchWallets()
        #expect(activeWallets.map(\.wallet.id) == [onlyWallet.id])
        #expect(await fixture.repositories.preferences.fetchPreferences().defaultWalletId == onlyWallet.id)
    }

    @Test func rejectsArchivedOrMissingWalletAndUnarchiveRestoresDefault() async throws {
        let fixture = try makeFixture()
        defer { UserDefaults(suiteName: fixture.suiteName)?.removePersistentDomain(forName: fixture.suiteName) }

        let manager = fixture.repositories.defaultWalletManager
        let cash = try Wallet(name: "Tiền mặt", icon: "banknote", color: "#1E7A4E")
        let bank = try Wallet(name: "VCB", icon: "building.columns", color: "#2563EB")
        _ = try await manager.upsertWallet(cash)
        try await Task.sleep(for: .milliseconds(5))
        _ = try await manager.upsertWallet(bank)

        try await manager.archiveWallet(id: bank.id)

        // Không được đặt ví đã lưu trữ hoặc ví không tồn tại làm ví mặc định.
        await #expect(throws: DefaultWalletError.walletNotActive(bank.id)) {
            try await manager.setDefaultWallet(id: bank.id)
        }

        let missingId = UUID()
        await #expect(throws: DefaultWalletError.walletNotActive(missingId)) {
            try await manager.setDefaultWallet(id: missingId)
        }
        await #expect(throws: RepositoryError.walletNotFound(missingId)) {
            try await manager.archiveWallet(id: missingId)
        }

        // Khôi phục ví đã lưu trữ khi cấu hình ví mặc định đang bị nil -> tự khôi phục ví mặc định hợp lệ.
        await fixture.repositories.preferences.setDefaultWalletId(nil)
        try await manager.unarchiveWallet(id: bank.id)

        let activeIds = try await fixture.repositories.wallets.fetchWallets().map(\.wallet.id)
        #expect(activeIds == [cash.id, bank.id])
        #expect(await fixture.repositories.preferences.fetchPreferences().defaultWalletId == cash.id)
    }

    @Test func resolveEffectiveDefaultWalletIdPureCases() throws {
        let first = try Wallet(name: "Ví 1", icon: "banknote", color: "#1E7A4E")
        let second = try Wallet(name: "Ví 2", icon: "creditcard", color: "#2563EB")
        let active = [
            WalletWithBalance(wallet: first, balance: .zero),
            WalletWithBalance(wallet: second, balance: .zero),
        ]

        let emptyResult = DefaultWalletManager.resolveEffectiveDefaultWalletId(from: [], storedDefaultId: first.id)
        #expect(emptyResult == nil)
        let keptResult = DefaultWalletManager.resolveEffectiveDefaultWalletId(from: active, storedDefaultId: second.id)
        #expect(keptResult == second.id)
        let invalidResult = DefaultWalletManager.resolveEffectiveDefaultWalletId(from: active, storedDefaultId: UUID())
        #expect(invalidResult == first.id)
        let nilResult = DefaultWalletManager.resolveEffectiveDefaultWalletId(from: active, storedDefaultId: nil)
        #expect(nilResult == first.id)
    }
}
