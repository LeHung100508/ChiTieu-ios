import Foundation
import Model
import SwiftData
import Testing

@testable import Data

@Suite("Migration")
struct MigrationTests {
    private struct SeededFixture {
        let walletId: UUID
        let categoryId: UUID
        let transactionId: UUID
        let budgetId: UUID
        let ruleId: UUID
        let rangeStart: Date
        let rangeEnd: Date
    }

    @Test func migrationPlanContainsOnlySchemaV1() throws {
        #expect(ChiTieuMigrationPlan.schemas.count == 1)
        let firstSchema = try #require(ChiTieuMigrationPlan.schemas.first)
        #expect(ObjectIdentifier(firstSchema) == ObjectIdentifier(SchemaV1.self))
        #expect(ChiTieuMigrationPlan.stages.isEmpty)
        #expect(SchemaV1.versionIdentifier == Schema.Version(1, 0, 0))
    }

    @Test func reopeningDiskStorePreservesAllV1Data() throws {
        // Mỗi test dùng một thư mục tạm riêng theo UUID để chạy song song không xung đột file.
        let tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ChiTieuMigrationTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        // Xóa cả thư mục con để dọn sạch luôn các file phụ SQLite (-wal, -shm) đi kèm file store.
        defer { try? FileManager.default.removeItem(at: tempDirectory) }

        let storeURL = tempDirectory.appendingPathComponent("chitieu-v1.store")

        // Phiên 1: ghi đủ 5 entity của SchemaV1 xuống đĩa trong hàm riêng để ARC giải phóng container sau khi lưu.
        let fixture = try seedDiskStore(at: storeURL)
        #expect(FileManager.default.fileExists(atPath: storeURL.path(percentEncoded: false)))

        // Phiên 2: mở lại đúng file store trên đĩa qua cùng PersistenceContainer (có ChiTieuMigrationPlan).
        let reopenedContainer = try PersistenceContainer.makeContainer(at: storeURL)
        let reopenedContext = ModelContext(reopenedContainer)

        let wallets = try DataQueries.fetchWalletsWithBalance(in: reopenedContext)
        #expect(wallets.count == 1)
        #expect(wallets.first?.wallet.id == fixture.walletId)
        #expect(wallets.first?.wallet.name == "Tiền mặt")
        #expect(wallets.first?.balance == 450_000)

        let categories = try DataQueries.fetchCategoryTree(in: reopenedContext)
        #expect(categories.count == 1)
        #expect(categories.first?.category.id == fixture.categoryId)
        #expect(categories.first?.category.name == "Ăn uống")

        let transactions = try DataQueries.fetchTransactions(
            from: fixture.rangeStart,
            to: fixture.rangeEnd,
            in: reopenedContext
        )
        #expect(transactions.count == 1)
        #expect(transactions.first?.id == fixture.transactionId)
        #expect(transactions.first?.amount == 50_000)
        #expect(transactions.first?.note == "Phở bò")

        let budgets = try reopenedContext.fetch(FetchDescriptor<BudgetEntity>())
        let budget = try #require(budgets.first).toDomain()
        #expect(budgets.count == 1)
        #expect(budget.id == fixture.budgetId)
        #expect(budget.amount == 3_000_000)
        #expect(budget.categoryId == fixture.categoryId)

        let rules = try reopenedContext.fetch(FetchDescriptor<KeywordRuleEntity>())
        let rule = try #require(rules.first).toDomain()
        #expect(rules.count == 1)
        #expect(rule.id == fixture.ruleId)
        #expect(rule.keyword == "pho")
        #expect(rule.categoryId == fixture.categoryId)
        #expect(rule.walletId == fixture.walletId)
    }

    private func seedDiskStore(at storeURL: URL) throws -> SeededFixture {
        let rangeStart = Date(timeIntervalSince1970: 1_700_000_000)
        let occurredAt = Date(timeIntervalSince1970: 1_700_000_500)
        let rangeEnd = Date(timeIntervalSince1970: 1_700_001_000)

        let container = try PersistenceContainer.makeContainer(at: storeURL)
        let context = ModelContext(container)

        let wallet = WalletEntity(name: "Tiền mặt", initialBalance: 500_000, icon: "banknote", color: "#1E7A4E")
        let food = CategoryEntity(name: "Ăn uống", typeRawValue: "EXPENSE", icon: "fork.knife", color: "#1E7A4E")
        let expense = TransactionEntity(
            typeRawValue: "EXPENSE",
            amount: 50_000,
            occurredAt: occurredAt,
            note: "Phở bò",
            wallet: wallet,
            category: food
        )
        let budget = BudgetEntity(amount: 3_000_000, periodRawValue: "MONTHLY", category: food)
        let rule = KeywordRuleEntity(keyword: "pho", hitCount: 2, category: food, wallet: wallet)

        context.insert(wallet)
        context.insert(food)
        context.insert(expense)
        context.insert(budget)
        context.insert(rule)
        try context.save()

        return SeededFixture(
            walletId: wallet.id,
            categoryId: food.id,
            transactionId: expense.id,
            budgetId: budget.id,
            ruleId: rule.id,
            rangeStart: rangeStart,
            rangeEnd: rangeEnd
        )
    }
}
