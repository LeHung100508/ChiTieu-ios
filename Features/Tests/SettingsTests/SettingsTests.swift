//
//  SettingsTests.swift
//  Features
//
//  Created by Le Hung on 14/11/26.
//

import CoreTesting
import Data
import Foundation
import Model
import Testing

@testable import Settings

private typealias DomainCategory = Model.Category

@MainActor
@Test func testSettingsInit() {
    _ = SettingsView()
    #expect(true)
}

@Test func fakeRepositoriesWorkInFeatureTestsWithAliasAndBalanceStream() async throws {
    let cash = try Wallet(
        name: "Tiền mặt",
        initialBalance: 200_000,
        icon: "banknote",
        color: "#1E7A4E",
        aliases: ["tm"]
    )
    let repositories = AppRepositories.makeFake(wallets: [cash])

    // Kiểm chứng luật trùng bí danh ngay trên FakeRepository.
    let duplicate = try Wallet(name: "Vietcombank", icon: "creditcard", color: "#2563EB", aliases: ["TIỀN MẶT"])
    await #expect(throws: RepositoryError.duplicateWalletAlias(alias: "TIỀN MẶT")) {
        try await repositories.wallets.upsertWallet(duplicate)
    }

    // Kiểm chứng AsyncStream số dư cập nhật khi ghi giao dịch vào FakeTransactionRepository.
    let stream = await repositories.wallets.observeWallets()
    var iterator = stream.makeAsyncIterator()

    let initial = try #require(await iterator.next())
    #expect(initial.first?.balance == 200_000)

    let expense = try Transaction(
        type: .expense,
        amount: 35_000,
        walletId: cash.id,
        occurredAt: Date(timeIntervalSince1970: 1_700_010_000)
    )
    _ = try await repositories.transactions.upsertTransaction(expense)

    let updated = try #require(await iterator.next())
    #expect(updated.first?.balance == 165_000)
}

@Test func fakeCategoryRepositoryBlocksDeleteWhenSoftDeletedTransactionExists() async throws {
    let cash = try Wallet(name: "Tiền mặt", icon: "banknote", color: "#1E7A4E")
    let food = try DomainCategory(name: "Ăn uống", type: .expense, icon: "fork.knife", color: "#1E7A4E")
    let now = Date(timeIntervalSince1970: 1_700_010_000)
    let lunch = try Transaction(type: .expense, amount: 40_000, walletId: cash.id, categoryId: food.id, occurredAt: now)

    let repositories = AppRepositories.makeFake(wallets: [cash], categories: [food], transactions: [lunch])
    try await repositories.transactions.softDeleteTransaction(id: lunch.id, at: now.addingTimeInterval(30))

    await #expect(throws: RepositoryError.categoryHasTransactions(categoryId: food.id)) {
        try await repositories.categories.deleteCategory(id: food.id)
    }
}

@Test func fakeCategoryRepositoryLocksTypeChangeEvenWithoutTransactions() async throws {
    let emptyCategory = try DomainCategory(name: "Ăn uống", type: .expense, icon: "fork.knife", color: "#1E7A4E")
    let repositories = AppRepositories.makeFake(categories: [emptyCategory])

    let flipped = try DomainCategory(
        id: emptyCategory.id,
        name: emptyCategory.name,
        type: .income,
        icon: emptyCategory.icon,
        color: emptyCategory.color
    )
    await #expect(throws: RepositoryError.cannotChangeCategoryType(categoryId: emptyCategory.id)) {
        try await repositories.categories.upsertCategory(flipped)
    }
}
