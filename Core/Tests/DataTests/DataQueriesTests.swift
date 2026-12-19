//
//  DataQueriesTests.swift
//  Core
//
//  Created by Le Hung on 14/12/26.
//

import Foundation
import Model
import SwiftData
import Testing

@testable import Data

@Suite("DataQueries")
struct DataQueriesTests {
    private let container: ModelContainer
    private let context: ModelContext

    init() throws {
        container = try PersistenceContainer.makeInMemoryContainer()
        context = ModelContext(container)
    }

    @Test func walletsSortedByCreatedAtAndArchiveFilter() throws {
        let firstTime = Date(timeIntervalSince1970: 1_700_000_100)
        let secondTime = Date(timeIntervalSince1970: 1_700_000_200)
        let thirdTime = Date(timeIntervalSince1970: 1_700_000_300)

        // Chèn cố ý ngược thứ tự createdAt để chứng minh SortDescriptor(\.createdAt) hoạt động.
        let thirdWallet = WalletEntity(
            name: "MoMo",
            icon: "wallet.bifold",
            color: "#A50064",
            isArchived: true,
            createdAt: thirdTime
        )
        let firstWallet = WalletEntity(name: "Tiền mặt", icon: "banknote", color: "#1E7A4E", createdAt: firstTime)
        let secondWallet = WalletEntity(name: "VCB", icon: "creditcard", color: "#006633", createdAt: secondTime)
        context.insert(thirdWallet)
        context.insert(firstWallet)
        context.insert(secondWallet)
        try context.save()

        let allWallets = try DataQueries.fetchWalletsWithBalance(includeArchived: true, in: context)
        #expect(allWallets.map(\.wallet.name) == ["Tiền mặt", "VCB", "MoMo"])

        let activeWallets = try DataQueries.fetchWalletsWithBalance(includeArchived: false, in: context)
        #expect(activeWallets.map(\.wallet.name) == ["Tiền mặt", "VCB"])

        let defaultWallets = try DataQueries.fetchWalletsWithBalance(in: context)
        #expect(defaultWallets.map(\.wallet.name) == ["Tiền mặt", "VCB"])
    }

    @Test func walletBalancesIncludeIncomeExpenseTransferAndIgnoreSoftDeleted() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let cash = WalletEntity(name: "Tiền mặt", initialBalance: 1_000_000, icon: "banknote", color: "#1E7A4E")
        let bank = WalletEntity(name: "VCB", initialBalance: 200_000, icon: "creditcard", color: "#006633")
        context.insert(cash)
        context.insert(bank)

        // Thu +500k vào cash, chi -150k từ cash, chuyển 300k từ cash -> bank.
        let income = TransactionEntity(typeRawValue: "INCOME", amount: 500_000, occurredAt: now, wallet: cash)
        let expense = TransactionEntity(typeRawValue: "EXPENSE", amount: 150_000, occurredAt: now, wallet: cash)
        let transfer = TransactionEntity(
            typeRawValue: "TRANSFER",
            amount: 300_000,
            occurredAt: now,
            wallet: cash,
            toWallet: bank
        )
        // Giao dịch đã xóa mềm (deletedAt != nil): KHÔNG được tính vào số dư.
        let softDeleted = TransactionEntity(
            typeRawValue: "EXPENSE",
            amount: 999_000,
            occurredAt: now,
            deletedAt: now,
            wallet: cash
        )
        for item in [income, expense, transfer, softDeleted] { context.insert(item) }
        try context.save()

        let results = try DataQueries.fetchWalletsWithBalance(in: context)
        let balanceById = Dictionary(uniqueKeysWithValues: results.map { ($0.wallet.id, $0.balance) })

        // cash = 1_000_000 + 500_000 - 150_000 - 300_000 = 1_050_000
        #expect(balanceById[cash.id] == 1_050_000)
        // bank = 200_000 + 300_000 = 500_000
        #expect(balanceById[bank.id] == 500_000)
    }

    @Test func skipsCorruptedTransactionsWithoutFailingQueries() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let mid = Date(timeIntervalSince1970: 1_700_000_500)
        let end = Date(timeIntervalSince1970: 1_700_001_000)

        let wallet = WalletEntity(name: "Tiền mặt", initialBalance: 500_000, icon: "banknote", color: "#1E7A4E")
        let food = CategoryEntity(name: "Ăn uống", typeRawValue: "EXPENSE", icon: "fork.knife", color: "#1E7A4E")
        let validTx = TransactionEntity(
            typeRawValue: "EXPENSE",
            amount: 45_000,
            occurredAt: mid,
            wallet: wallet,
            category: food
        )
        // Mô phỏng bản ghi lỗi đồng bộ CloudKit thiếu quan hệ `wallet` bắt buộc.
        let corruptedTx = TransactionEntity(
            typeRawValue: "EXPENSE",
            amount: 80_000,
            occurredAt: mid,
            wallet: nil,
            category: food
        )
        context.insert(wallet)
        context.insert(food)
        context.insert(validTx)
        context.insert(corruptedTx)
        try context.save()

        let wallets = try DataQueries.fetchWalletsWithBalance(in: context)
        #expect(wallets.first?.balance == 455_000)

        let txs = try DataQueries.fetchTransactions(from: start, to: end, in: context)
        #expect(txs.map(\.id) == [validTx.id])

        let totals = try DataQueries.fetchCategoryTotals(type: .expense, from: start, to: end, in: context)
        #expect(totals.first?.total == 45_000)
    }

    @Test func categoryTreeFiltersTypeHiddenAndPreservesOrder() throws {
        let food = CategoryEntity(
            name: "Ăn uống", typeRawValue: "EXPENSE", icon: "fork.knife", color: "#1", sortOrder: 1)
        let coffee = CategoryEntity(
            name: "Cà phê",
            typeRawValue: "EXPENSE",
            icon: "cup.and.saucer",
            color: "#2",
            sortOrder: 2,
            parent: food
        )
        let breakfast = CategoryEntity(
            name: "Ăn sáng",
            typeRawValue: "EXPENSE",
            icon: "sunrise",
            color: "#3",
            sortOrder: 1,
            parent: food
        )
        let hiddenParent = CategoryEntity(
            name: "Đã ẩn",
            typeRawValue: "EXPENSE",
            icon: "eye.slash",
            color: "#4",
            isHidden: true,
            sortOrder: 2
        )
        let childOfHidden = CategoryEntity(
            name: "Con của ẩn",
            typeRawValue: "EXPENSE",
            icon: "tag",
            color: "#5",
            sortOrder: 1,
            parent: hiddenParent
        )
        let salary = CategoryEntity(name: "Lương", typeRawValue: "INCOME", icon: "briefcase", color: "#6", sortOrder: 1)
        for cat in [food, coffee, breakfast, hiddenParent, childOfHidden, salary] { context.insert(cat) }
        try context.save()

        let visibleExpenseTree = try DataQueries.fetchCategoryTree(type: .expense, includeHidden: false, in: context)
        #expect(visibleExpenseTree.map(\.category.id) == [food.id])
        #expect(visibleExpenseTree.first?.children.map(\.id) == [breakfast.id, coffee.id])

        let allExpenseTree = try DataQueries.fetchCategoryTree(type: .expense, includeHidden: true, in: context)
        #expect(allExpenseTree.map(\.category.id) == [food.id, hiddenParent.id])

        let incomeTree = try DataQueries.fetchCategoryTree(type: .income, includeHidden: false, in: context)
        #expect(incomeTree.map(\.category.id) == [salary.id])
    }

    @Test func transactionsInHalfOpenDateRangeAndIgnoreSoftDeleted() throws {
        let before = Date(timeIntervalSince1970: 1_700_000_000)
        let start = Date(timeIntervalSince1970: 1_700_001_000)
        let inside = Date(timeIntervalSince1970: 1_700_002_000)
        let end = Date(timeIntervalSince1970: 1_700_003_000)

        let wallet = WalletEntity(name: "Tiền mặt", icon: "banknote", color: "#1E7A4E")
        context.insert(wallet)

        let txBefore = TransactionEntity(amount: 10_000, occurredAt: before, wallet: wallet)
        let txAtStart = TransactionEntity(amount: 20_000, occurredAt: start, wallet: wallet)
        let txInside = TransactionEntity(amount: 30_000, occurredAt: inside, wallet: wallet)
        let txAtEnd = TransactionEntity(amount: 40_000, occurredAt: end, wallet: wallet)
        let txDeleted = TransactionEntity(amount: 50_000, occurredAt: inside, deletedAt: inside, wallet: wallet)
        for item in [txBefore, txAtStart, txInside, txAtEnd, txDeleted] { context.insert(item) }
        try context.save()

        let results = try DataQueries.fetchTransactions(from: start, to: end, in: context)
        // Giữ txInside (mới hơn) trước txAtStart; loại txBefore, txAtEnd và txDeleted.
        #expect(results.map(\.id) == [txInside.id, txAtStart.id])
    }

    @Test func categoryTotalsRollUpChildrenIntoParentAndIgnoreIncomeOrDeleted() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let inside = Date(timeIntervalSince1970: 1_700_000_500)
        let end = Date(timeIntervalSince1970: 1_700_001_000)

        let wallet = WalletEntity(name: "Tiền mặt", icon: "banknote", color: "#1E7A4E")
        let food = CategoryEntity(name: "Ăn uống", typeRawValue: "EXPENSE", icon: "fork.knife", color: "#1")
        let coffee = CategoryEntity(name: "Cà phê", typeRawValue: "EXPENSE", icon: "cup", color: "#2", parent: food)
        let transport = CategoryEntity(name: "Di chuyển", typeRawValue: "EXPENSE", icon: "car", color: "#3")
        let grab = CategoryEntity(name: "Grab", typeRawValue: "EXPENSE", icon: "car", color: "#4", parent: transport)
        let salary = CategoryEntity(name: "Lương", typeRawValue: "INCOME", icon: "briefcase", color: "#5")
        context.insert(wallet)
        for cat in [food, coffee, transport, grab, salary] { context.insert(cat) }

        let txs = [
            TransactionEntity(
                typeRawValue: "EXPENSE", amount: 100_000, occurredAt: inside, wallet: wallet, category: food),
            TransactionEntity(
                typeRawValue: "EXPENSE", amount: 45_000, occurredAt: inside, wallet: wallet, category: coffee),
            TransactionEntity(
                typeRawValue: "EXPENSE", amount: 60_000, occurredAt: inside, wallet: wallet, category: grab),
            TransactionEntity(
                typeRawValue: "INCOME", amount: 9_000_000, occurredAt: inside, wallet: wallet, category: salary),
            TransactionEntity(
                typeRawValue: "EXPENSE",
                amount: 500_000,
                occurredAt: inside,
                deletedAt: inside,
                wallet: wallet,
                category: food
            ),
        ]
        for item in txs { context.insert(item) }
        try context.save()

        let totals = try DataQueries.fetchCategoryTotals(type: .expense, from: start, to: end, in: context)
        let byId = Dictionary(uniqueKeysWithValues: totals.map { ($0.categoryId, $0) })

        // Ăn uống: 100k trực tiếp + 45k từ Cà phê = 145k; đứng đầu vì total lớn nhất.
        #expect(totals.first?.categoryId == food.id)
        #expect(byId[food.id] == CategoryTotal(categoryId: food.id, directTotal: 100_000, total: 145_000))
        #expect(byId[coffee.id] == CategoryTotal(categoryId: coffee.id, directTotal: 45_000, total: 45_000))
        // Di chuyển: 0đ trực tiếp nhưng vẫn xuất hiện với 60k cộng dồn từ Grab.
        #expect(byId[transport.id] == CategoryTotal(categoryId: transport.id, directTotal: 0, total: 60_000))
        #expect(byId[grab.id] == CategoryTotal(categoryId: grab.id, directTotal: 60_000, total: 60_000))
        #expect(byId[salary.id] == nil)
    }
}
