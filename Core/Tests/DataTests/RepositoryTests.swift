//
//  RepositoryTests.swift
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

@Suite("WalletAndCategoryRepositories")
struct WalletAndCategoryRepositoryTests {
    private let container: ModelContainer
    private let repositories: AppRepositories

    init() throws {
        let container = try PersistenceContainer.makeInMemoryContainer()
        self.container = container
        self.repositories = AppRepositories(modelContainer: container)
    }

    @Test func walletRenameInPlacePreservesCreationOrderAndArchiveFilter() async throws {
        let firstWallet = try Wallet(name: "Ví A", initialBalance: 100_000, icon: "banknote", color: "#1E7A4E")
        let secondWallet = try Wallet(name: "Ví B", initialBalance: 200_000, icon: "creditcard", color: "#2563EB")

        let firstId = try await repositories.wallets.upsertWallet(firstWallet)
        #expect(firstId == firstWallet.id)
        try await Task.sleep(for: .milliseconds(5))
        _ = try await repositories.wallets.upsertWallet(secondWallet)

        // Đổi tên "Ví A" -> "Ví Z": sửa tại chỗ phải giữ nguyên `createdAt` và đứng trước "Ví B" (ghi chú 5a).
        let renamedFirst = try Wallet(
            id: firstWallet.id,
            name: "Ví Z",
            initialBalance: 150_000,
            icon: firstWallet.icon,
            color: firstWallet.color
        )
        _ = try await repositories.wallets.upsertWallet(renamedFirst)

        let active = try await repositories.wallets.fetchWallets()
        #expect(active.map(\.wallet.id) == [firstWallet.id, secondWallet.id])
        #expect(active.first?.wallet.name == "Ví Z")
        #expect(active.first?.balance == 150_000)

        try await repositories.wallets.setArchived(true, walletId: secondWallet.id)
        let afterArchive = try await repositories.wallets.fetchWallets()
        #expect(afterArchive.map(\.wallet.id) == [firstWallet.id])

        let withArchived = try await repositories.wallets.fetchWallets(includeArchived: true)
        #expect(withArchived.map(\.wallet.id) == [firstWallet.id, secondWallet.id])

        let missingId = UUID()
        await #expect(throws: RepositoryError.walletNotFound(missingId)) {
            try await repositories.wallets.setArchived(true, walletId: missingId)
        }
    }

    @Test func walletRejectsDuplicateAliasesNormalizedVietnamese() async throws {
        // Trùng ngay trong cùng một ví (khác dấu, chữ hoa/thường và chữ đ).
        let duplicateInside = try Wallet(
            name: "Tiền mặt",
            icon: "banknote",
            color: "#1E7A4E",
            aliases: ["Tiền Đi Chợ", "tien di cho"]
        )
        await #expect(throws: RepositoryError.duplicateWalletAlias(alias: "tien di cho")) {
            try await repositories.wallets.upsertWallet(duplicateInside)
        }

        let cash = try Wallet(name: "Tiền mặt", icon: "banknote", color: "#1E7A4E", aliases: ["Ví Đỏ", "tm"])
        _ = try await repositories.wallets.upsertWallet(cash)

        // Cập nhật lại chính ví đó với bí danh cũ phải thành công.
        let updatedCash = try Wallet(
            id: cash.id,
            name: "Tiền mặt",
            initialBalance: 50_000,
            icon: cash.icon,
            color: cash.color,
            aliases: ["Ví Đỏ", "tm"]
        )
        _ = try await repositories.wallets.upsertWallet(updatedCash)

        // Ví khác dùng bí danh trùng với bí danh ví đầu.
        let collideAlias = try Wallet(name: "VCB", icon: "building.columns", color: "#2563EB", aliases: ["vi do"])
        await #expect(throws: RepositoryError.duplicateWalletAlias(alias: "vi do")) {
            try await repositories.wallets.upsertWallet(collideAlias)
        }

        // Ví khác dùng bí danh hoặc tên trùng tên ví đầu.
        let collideWithName = try Wallet(
            name: "TPBank",
            icon: "building.columns",
            color: "#7C3AED",
            aliases: ["  tien   mat "]
        )
        await #expect(throws: RepositoryError.duplicateWalletAlias(alias: "  tien   mat ")) {
            try await repositories.wallets.upsertWallet(collideWithName)
        }

        let sameNameWallet = try Wallet(name: "TIEN MAT", icon: "creditcard", color: "#2563EB")
        await #expect(throws: RepositoryError.duplicateWalletAlias(alias: "TIEN MAT")) {
            try await repositories.wallets.upsertWallet(sameNameWallet)
        }
    }

    @Test func categoryTreeValidationAndTypeChangeLock() async throws {
        let parent = try DomainCategory(name: "Ăn uống", type: .expense, icon: "fork.knife", color: "#1E7A4E")
        let child = try DomainCategory(
            name: "Cà phê",
            type: .expense,
            parentId: parent.id,
            icon: "cup.and.saucer",
            color: "#1E7A4E"
        )
        _ = try await repositories.categories.upsertCategory(parent)
        _ = try await repositories.categories.upsertCategory(child)

        // Chặn tạo con cấp 2 (cháu) và con khác loại Chi/Thu.
        let grandchild = try DomainCategory(
            name: "Trà sữa",
            type: .expense,
            parentId: child.id,
            icon: "cup.and.saucer",
            color: "#1E7A4E"
        )
        await #expect(throws: RepositoryError.invalidCategoryParent(categoryId: child.id)) {
            try await repositories.categories.upsertCategory(grandchild)
        }

        let mismatched = try DomainCategory(
            name: "Thưởng ăn",
            type: .income,
            parentId: parent.id,
            icon: "gift",
            color: "#059669"
        )
        await #expect(throws: RepositoryError.invalidCategoryParent(categoryId: parent.id)) {
            try await repositories.categories.upsertCategory(mismatched)
        }

        // Chặn đổi loại Chi -> Thu với mọi danh mục đã có, kể cả danh mục chưa có con hay giao dịch.
        let flippedParent = try DomainCategory(
            id: parent.id, name: parent.name, type: .income, icon: parent.icon, color: parent.color
        )
        await #expect(throws: RepositoryError.cannotChangeCategoryType(categoryId: parent.id)) {
            try await repositories.categories.upsertCategory(flippedParent)
        }

        let flippedChild = try DomainCategory(
            id: child.id, name: child.name, type: .income, icon: child.icon, color: child.color
        )
        await #expect(throws: RepositoryError.cannotChangeCategoryType(categoryId: child.id)) {
            try await repositories.categories.upsertCategory(flippedChild)
        }

        // Ẩn cha thì cả con cũng không hiện khi includeHidden == false.
        try await repositories.categories.setHidden(true, categoryId: parent.id)
        #expect(try await repositories.categories.fetchCategoryTree().isEmpty)

        let fullTree = try await repositories.categories.fetchCategoryTree(includeHidden: true)
        #expect(fullTree.first?.children.map(\.id) == [child.id])
    }

    @Test func categoryDeleteBlockedByChildrenActiveOrSoftDeletedTransactions() async throws {
        let wallet = try Wallet(name: "Tiền mặt", icon: "banknote", color: "#1E7A4E")
        _ = try await repositories.wallets.upsertWallet(wallet)

        let parent = try DomainCategory(name: "Mua sắm", type: .expense, icon: "bag", color: "#EA580C")
        let child = try DomainCategory(
            name: "Quần áo",
            type: .expense,
            parentId: parent.id,
            icon: "tshirt",
            color: "#EA580C"
        )
        let unused = try DomainCategory(name: "Tạm", type: .expense, icon: "tag", color: "#64748B")
        _ = try await repositories.categories.upsertCategory(parent)
        _ = try await repositories.categories.upsertCategory(child)
        _ = try await repositories.categories.upsertCategory(unused)

        await #expect(throws: RepositoryError.categoryHasChildren(categoryId: parent.id)) {
            try await repositories.categories.deleteCategory(id: parent.id)
        }

        let now = Date(timeIntervalSince1970: 1_700_000_500)
        let transaction = try Transaction(
            type: .expense,
            amount: 120_000,
            walletId: wallet.id,
            categoryId: child.id,
            occurredAt: now
        )
        _ = try await repositories.transactions.upsertTransaction(transaction)

        await #expect(throws: RepositoryError.categoryHasTransactions(categoryId: child.id)) {
            try await repositories.categories.deleteCategory(id: child.id)
        }

        // Xóa mềm giao dịch -> vẫn phải chặn xóa danh mục để Hoàn tác không mất danh mục (phương án 4A).
        try await repositories.transactions.softDeleteTransaction(id: transaction.id, at: now.addingTimeInterval(60))
        await #expect(throws: RepositoryError.categoryHasTransactions(categoryId: child.id)) {
            try await repositories.categories.deleteCategory(id: child.id)
        }

        // Danh mục rỗng xóa thành công.
        try await repositories.categories.deleteCategory(id: unused.id)
        let tree = try await repositories.categories.fetchCategoryTree()
        #expect(tree.map(\.category.id) == [parent.id])
    }
}

@Suite("TransactionRepositories")
struct TransactionRepositoryTests {
    private let container: ModelContainer
    private let repositories: AppRepositories

    init() throws {
        let container = try PersistenceContainer.makeInMemoryContainer()
        self.container = container
        self.repositories = AppRepositories(modelContainer: container)
    }

    @Test func transactionUpsertRejectsMissingReferences() async throws {
        let cash = try Wallet(name: "Tiền mặt", icon: "banknote", color: "#1E7A4E")
        _ = try await repositories.wallets.upsertWallet(cash)
        let occurredAt = Date(timeIntervalSince1970: 1_700_010_000)

        let missingWalletId = UUID()
        let missingWalletTx = try Transaction(
            type: .expense,
            amount: 50_000,
            walletId: missingWalletId,
            occurredAt: occurredAt
        )
        await #expect(throws: RepositoryError.walletNotFound(missingWalletId)) {
            try await repositories.transactions.upsertTransaction(missingWalletTx)
        }

        let missingCategoryId = UUID()
        let missingCategoryTx = try Transaction(
            type: .expense,
            amount: 50_000,
            walletId: cash.id,
            categoryId: missingCategoryId,
            occurredAt: occurredAt
        )
        await #expect(throws: RepositoryError.categoryNotFound(missingCategoryId)) {
            try await repositories.transactions.upsertTransaction(missingCategoryTx)
        }
    }

    @Test func transactionSoftDeleteRestoreAndCategoryRollup() async throws {
        let cash = try Wallet(name: "Tiền mặt", initialBalance: 500_000, icon: "banknote", color: "#1E7A4E")
        let bank = try Wallet(name: "MBBank", initialBalance: 1_000_000, icon: "building.columns", color: "#2563EB")
        _ = try await repositories.wallets.upsertWallet(cash)
        _ = try await repositories.wallets.upsertWallet(bank)

        let food = try DomainCategory(name: "Ăn uống", type: .expense, icon: "fork.knife", color: "#1E7A4E")
        let coffee = try DomainCategory(
            name: "Cà phê", type: .expense, parentId: food.id, icon: "cup.and.saucer", color: "#1E7A4E"
        )
        _ = try await repositories.categories.upsertCategory(food)
        _ = try await repositories.categories.upsertCategory(coffee)

        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let end = Date(timeIntervalSince1970: 1_700_086_400)
        let occurredAt = Date(timeIntervalSince1970: 1_700_010_000)

        let coffeeTx = try Transaction(
            type: .expense, amount: 45_000, walletId: cash.id, categoryId: coffee.id, occurredAt: occurredAt
        )
        let transferTx = try Transaction(
            type: .transfer, amount: 200_000, walletId: bank.id, toWalletId: cash.id,
            occurredAt: occurredAt.addingTimeInterval(60)
        )
        _ = try await repositories.transactions.upsertTransaction(coffeeTx)
        _ = try await repositories.transactions.upsertTransaction(transferTx)

        let balances = Dictionary(
            uniqueKeysWithValues: try await repositories.wallets.fetchWallets().map { ($0.wallet.id, $0.balance) }
        )
        #expect(balances[cash.id] == 655_000)
        #expect(balances[bank.id] == 800_000)

        let totals = Dictionary(
            uniqueKeysWithValues: try await repositories.transactions
                .fetchCategoryTotals(from: start, to: end)
                .map { ($0.categoryId, $0) }
        )
        #expect(totals[coffee.id]?.directTotal == 45_000)
        #expect(totals[food.id]?.total == 45_000)

        // Xóa mềm giao dịch cà phê -> biến mất khỏi danh sách, tổng danh mục và hoàn lại số dư ví.
        try await repositories.transactions.softDeleteTransaction(
            id: coffeeTx.id, at: occurredAt.addingTimeInterval(120)
        )
        let remaining = try await repositories.transactions.fetchTransactions(from: start, to: end)
        #expect(remaining.map(\.id) == [transferTx.id])
        #expect(try await repositories.transactions.fetchCategoryTotals(from: start, to: end).isEmpty)

        // Hoàn tác -> giao dịch và số dư quay lại đúng như trước.
        try await repositories.transactions.restoreTransaction(id: coffeeTx.id)
        #expect(try await repositories.transactions.fetchTransactions(from: start, to: end).count == 2)
        let cashBalance = try await repositories.wallets.fetchWallets().first { $0.wallet.id == cash.id }?.balance
        #expect(cashBalance == 655_000)
    }
}
