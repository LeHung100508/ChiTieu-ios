//
//  DataLifecycleTests.swift
//  Core
//
//  Created by Le Hung on 16/12/26.
//

import Foundation
import Model
import SwiftData
import Testing

@testable import Data

@Suite("DataLifecycle")
struct DataLifecycleTests {
    private let container: ModelContainer
    private let context: ModelContext

    init() throws {
        container = try PersistenceContainer.makeInMemoryContainer()
        context = ModelContext(container)
    }

    @Test func updatingWalletInPlacePreservesCreatedAtAndOrder() throws {
        let firstTime = Date(timeIntervalSince1970: 1_700_000_100)
        let secondTime = Date(timeIntervalSince1970: 1_700_000_200)

        let firstWallet = WalletEntity(
            name: "Tiền mặt",
            initialBalance: 500_000,
            icon: "banknote",
            color: "#1E7A4E",
            createdAt: firstTime
        )
        let secondWallet = WalletEntity(
            name: "VCB",
            initialBalance: 200_000,
            icon: "creditcard",
            color: "#006633",
            createdAt: secondTime
        )
        let firstId = firstWallet.id
        let secondId = secondWallet.id

        context.insert(firstWallet)
        context.insert(secondWallet)
        try context.save()

        let initialWallets = try DataQueries.fetchWalletsWithBalance(in: context)
        #expect(initialWallets.map(\.wallet.id) == [firstId, secondId])

        // Fetch đúng entity đang có và sửa tại chỗ (không tạo WalletEntity mới để giữ nguyên createdAt).
        let descriptor = FetchDescriptor<WalletEntity>(predicate: #Predicate { $0.id == firstId })
        let fetched = try #require(try context.fetch(descriptor).first)
        // Đổi tên sang "ZaloPay" (sau "VCB" theo chữ cái) để chứng minh thứ tự vẫn bám theo createdAt.
        fetched.name = "ZaloPay"
        fetched.icon = "wallet.pass"
        fetched.initialBalance = 750_000
        fetched.aliases = ["zlp", "vi chinh"]
        try context.save()

        let refetched = try #require(try context.fetch(descriptor).first)
        #expect(refetched.createdAt == firstTime)

        let updatedWallets = try DataQueries.fetchWalletsWithBalance(in: context)
        #expect(updatedWallets.map(\.wallet.id) == [firstId, secondId])
        #expect(updatedWallets.map(\.wallet.name) == ["ZaloPay", "VCB"])
        #expect(updatedWallets.first?.wallet.icon == "wallet.pass")
        #expect(updatedWallets.first?.wallet.aliases == ["zlp", "vi chinh"])
        #expect(updatedWallets.first?.balance == 750_000)
    }

    @Test func updatingTransactionInPlaceUpdatesQueriesAndBalance() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let occurredAt = Date(timeIntervalSince1970: 1_700_000_500)
        let editedAt = Date(timeIntervalSince1970: 1_700_000_800)
        let end = Date(timeIntervalSince1970: 1_700_001_000)

        let wallet = WalletEntity(name: "Tiền mặt", initialBalance: 1_000_000, icon: "banknote", color: "#1E7A4E")
        let food = CategoryEntity(name: "Ăn uống", typeRawValue: "EXPENSE", icon: "fork.knife", color: "#1E7A4E")
        let expense = TransactionEntity(
            typeRawValue: "EXPENSE",
            amount: 100_000,
            occurredAt: occurredAt,
            note: "Cà phê",
            wallet: wallet,
            category: food
        )
        let transactionId = expense.id

        context.insert(wallet)
        context.insert(food)
        context.insert(expense)
        try context.save()

        #expect(try DataQueries.fetchWalletsWithBalance(in: context).first?.balance == 900_000)

        // Sửa trực tiếp giao dịch đã lưu rồi save().
        let descriptor = FetchDescriptor<TransactionEntity>(predicate: #Predicate { $0.id == transactionId })
        let fetched = try #require(try context.fetch(descriptor).first)
        fetched.amount = 150_000
        fetched.note = "Cà phê và bánh"
        fetched.updatedAt = editedAt
        try context.save()

        let transactions = try DataQueries.fetchTransactions(from: start, to: end, in: context)
        #expect(transactions.count == 1)
        #expect(transactions.first?.id == transactionId)
        #expect(transactions.first?.amount == 150_000)
        #expect(transactions.first?.note == "Cà phê và bánh")
        #expect(transactions.first?.updatedAt == editedAt)
        #expect(try DataQueries.fetchWalletsWithBalance(in: context).first?.balance == 850_000)
    }

    @Test func softDeleteAndUndoLifecycleUpdatesListTotalsAndBalance() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let occurredAt = Date(timeIntervalSince1970: 1_700_000_500)
        let deletedAt = Date(timeIntervalSince1970: 1_700_000_600)
        let end = Date(timeIntervalSince1970: 1_700_001_000)

        let wallet = WalletEntity(name: "Tiền mặt", initialBalance: 500_000, icon: "banknote", color: "#1E7A4E")
        let food = CategoryEntity(name: "Ăn uống", typeRawValue: "EXPENSE", icon: "fork.knife", color: "#1E7A4E")
        let expense = TransactionEntity(
            typeRawValue: "EXPENSE",
            amount: 80_000,
            occurredAt: occurredAt,
            note: "Bún bò",
            wallet: wallet,
            category: food
        )
        let transactionId = expense.id

        context.insert(wallet)
        context.insert(food)
        context.insert(expense)
        try context.save()

        // Trạng thái ban đầu: giao dịch hiển thị và đã trừ vào số dư + tổng danh mục.
        #expect(try DataQueries.fetchTransactions(from: start, to: end, in: context).count == 1)
        #expect(try DataQueries.fetchCategoryTotals(from: start, to: end, in: context).first?.total == 80_000)
        #expect(try DataQueries.fetchWalletsWithBalance(in: context).first?.balance == 420_000)

        // Bước xóa mềm: đặt deletedAt != nil rồi lưu.
        let descriptor = FetchDescriptor<TransactionEntity>(predicate: #Predicate { $0.id == transactionId })
        let fetched = try #require(try context.fetch(descriptor).first)
        fetched.deletedAt = deletedAt
        try context.save()

        #expect(try DataQueries.fetchTransactions(from: start, to: end, in: context).isEmpty)
        #expect(try DataQueries.fetchCategoryTotals(from: start, to: end, in: context).isEmpty)
        #expect(try DataQueries.fetchWalletsWithBalance(in: context).first?.balance == 500_000)

        // Bước hoàn tác (Undo): xóa deletedAt về nil rồi lưu lại.
        fetched.deletedAt = nil
        try context.save()

        let restored = try DataQueries.fetchTransactions(from: start, to: end, in: context)
        #expect(restored.count == 1)
        #expect(restored.first?.id == transactionId)
        #expect(restored.first?.amount == 80_000)
        #expect(try DataQueries.fetchCategoryTotals(from: start, to: end, in: context).first?.total == 80_000)
        #expect(try DataQueries.fetchWalletsWithBalance(in: context).first?.balance == 420_000)
    }
}
