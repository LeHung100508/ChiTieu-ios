//
//  RepositoryStreamTests.swift
//  Core
//
//  Created by Le Hung on 19/12/26.
//

import Data
import Foundation
import Model
import SwiftData
import Testing

private typealias DomainCategory = Model.Category

@Suite("RepositoryStreams")
struct RepositoryStreamTests {
    private let container: ModelContainer
    private let repositories: AppRepositories

    init() throws {
        let container = try PersistenceContainer.makeInMemoryContainer()
        self.container = container
        self.repositories = AppRepositories(modelContainer: container)
    }

    @Test func walletStreamEmitsOnWalletAndTransactionChanges() async throws {
        let stream = await repositories.wallets.observeWallets()
        var iterator = stream.makeAsyncIterator()

        let initial = try #require(await iterator.next())
        #expect(initial.isEmpty)

        let cash = try Wallet(name: "Tiền mặt", initialBalance: 300_000, icon: "banknote", color: "#1E7A4E")
        _ = try await repositories.wallets.upsertWallet(cash)

        let afterInsert = try #require(await iterator.next())
        #expect(afterInsert.count == 1)
        #expect(afterInsert.first?.balance == 300_000)

        // Ghi qua TransactionRepository (actor khác, cùng ModelContainer) vẫn kích hoạt observeWallets.
        let expense = try Transaction(
            type: .expense,
            amount: 50_000,
            walletId: cash.id,
            occurredAt: Date(timeIntervalSince1970: 1_700_010_000)
        )
        _ = try await repositories.transactions.upsertTransaction(expense)

        let afterExpense = try #require(await iterator.next())
        #expect(afterExpense.first?.balance == 250_000)
    }

    @Test func categoryAndTransactionStreamsEmitOnMutations() async throws {
        let wallet = try Wallet(name: "Tiền mặt", icon: "banknote", color: "#1E7A4E")
        _ = try await repositories.wallets.upsertWallet(wallet)

        let categoryStream = await repositories.categories.observeCategoryTree()
        var categoryIterator = categoryStream.makeAsyncIterator()

        let initialCategories = try #require(await categoryIterator.next())
        #expect(initialCategories.isEmpty)

        let food = try DomainCategory(name: "Ăn uống", type: .expense, icon: "fork.knife", color: "#1E7A4E")
        _ = try await repositories.categories.upsertCategory(food)

        let updatedCategories = try #require(await categoryIterator.next())
        #expect(updatedCategories.map(\.category.id) == [food.id])

        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let end = Date(timeIntervalSince1970: 1_700_086_400)
        let occurredAt = Date(timeIntervalSince1970: 1_700_020_000)

        let txStream = await repositories.transactions.observeTransactions(from: start, to: end)
        var txIterator = txStream.makeAsyncIterator()
        let totalsStream = await repositories.transactions.observeCategoryTotals(from: start, to: end)
        var totalsIterator = totalsStream.makeAsyncIterator()

        #expect(try #require(await txIterator.next()).isEmpty)
        #expect(try #require(await totalsIterator.next()).isEmpty)

        let lunch = try Transaction(
            type: .expense,
            amount: 65_000,
            walletId: wallet.id,
            categoryId: food.id,
            occurredAt: occurredAt
        )
        _ = try await repositories.transactions.upsertTransaction(lunch)

        let emittedTransactions = try #require(await txIterator.next())
        let emittedTotals = try #require(await totalsIterator.next())
        #expect(emittedTransactions.map(\.id) == [lunch.id])
        #expect(emittedTotals.first?.total == 65_000)
    }
}
