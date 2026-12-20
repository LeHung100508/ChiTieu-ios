//
//  EntityMappingTests.swift
//  Core
//
//  Created by Le Hung on 13/12/26.
//

import Foundation
import Model
import SwiftData
import Testing

@testable import Data

private typealias DomainCategory = Model.Category

@Suite("EntityMapping")
struct EntityMappingTests {
    private let container: ModelContainer
    private let context: ModelContext

    init() throws {
        container = try PersistenceContainer.makeInMemoryContainer()
        context = ModelContext(container)
    }

    @Test func walletRoundTrip() throws {
        let wallet = try Wallet(
            name: "Ví chính",
            initialBalance: -200_000,
            icon: "banknote",
            color: "#1E7A4E",
            aliases: ["vi chinh", "cash", "tien mat"],
            isArchived: true
        )
        let fixedDate = Date.now
        let entity = WalletEntity(from: wallet, createdAt: fixedDate)
        context.insert(entity)
        try context.save()
        #expect(try entity.toDomain() == wallet)
        #expect(entity.createdAt == fixedDate)
    }

    @Test func categoryRoundTripIncludingSeededAndChild() throws {
        let parent = try DomainCategory(
            type: .expense,
            icon: "fork.knife",
            color: "#1E7A4E",
            sortOrder: 1,
            seedKey: "food"
        )
        let parentEntity = CategoryEntity(from: parent)
        context.insert(parentEntity)

        let child = try DomainCategory(
            name: "Cà phê",
            type: .expense,
            parentId: parent.id,
            icon: "cup.and.saucer",
            color: "#8B5E3C",
            isHidden: true,
            sortOrder: 2
        )
        let childEntity = CategoryEntity(from: child, parent: parentEntity)
        context.insert(childEntity)
        try context.save()

        #expect(try parentEntity.toDomain() == parent)
        #expect(try childEntity.toDomain() == child)
    }

    @Test func transactionRoundTripExpenseWithSoftDelete() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let wallet = try WalletEntity(
            from: Wallet(name: "Tiền mặt", initialBalance: 500_000, icon: "banknote", color: "#1E7A4E")
        )
        let category = try CategoryEntity(
            from: DomainCategory(type: .expense, icon: "fork.knife", color: "#1E7A4E", seedKey: "food")
        )
        context.insert(wallet)
        context.insert(category)

        let expense = try Transaction(
            type: .expense,
            amount: 45_000,
            walletId: wallet.id,
            categoryId: category.id,
            occurredAt: now,
            note: "Phở bò",
            rawInput: "phở 45k",
            source: .text,
            createdAt: now
        )
        let expenseEntity = TransactionEntity(from: expense, wallet: wallet, category: category, deletedAt: now)
        context.insert(expenseEntity)
        try context.save()

        #expect(try expenseEntity.toDomain() == expense)
        #expect(expenseEntity.deletedAt == now)
    }

    @Test func transactionRoundTripTransferBetweenTwoWallets() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let walletA = try WalletEntity(
            from: Wallet(name: "Tiền mặt", initialBalance: 500_000, icon: "banknote", color: "#1E7A4E")
        )
        let walletB = try WalletEntity(
            from: Wallet(name: "VCB", icon: "creditcard", color: "#006633")
        )
        context.insert(walletA)
        context.insert(walletB)

        let transfer = try Transaction(
            type: .transfer,
            amount: 100_000,
            walletId: walletA.id,
            toWalletId: walletB.id,
            occurredAt: now,
            note: "Nạp ngân hàng",
            rawInput: "chuyển 100k sang VCB",
            source: .text,
            createdAt: now
        )
        let transferEntity = TransactionEntity(from: transfer, wallet: walletA, toWallet: walletB)
        context.insert(transferEntity)
        try context.save()

        #expect(try transferEntity.toDomain() == transfer)
        #expect(transferEntity.deletedAt == nil)
    }

    @Test func budgetRoundTripOverallAndPerCategory() throws {
        let category = try CategoryEntity(
            from: DomainCategory(type: .expense, icon: "fork.knife", color: "#1E7A4E", seedKey: "food")
        )
        context.insert(category)

        let overall = try Budget(amount: 10_000_000)
        let overallEntity = BudgetEntity(from: overall)

        let perCategory = try Budget(amount: 3_000_000, categoryId: category.id)
        let perCategoryEntity = BudgetEntity(from: perCategory, category: category)

        context.insert(overallEntity)
        context.insert(perCategoryEntity)
        try context.save()

        #expect(try overallEntity.toDomain() == overall)
        #expect(try perCategoryEntity.toDomain() == perCategory)
    }

    @Test func keywordRuleRoundTrip() throws {
        let category = try CategoryEntity(
            from: DomainCategory(type: .expense, icon: "car", color: "#2B6CB0", seedKey: "transport")
        )
        let wallet = try WalletEntity(
            from: Wallet(name: "MoMo", icon: "wallet.bifold", color: "#A50064")
        )
        context.insert(category)
        context.insert(wallet)

        let ruleWithWallet = try KeywordRule(
            keyword: "grab",
            categoryId: category.id,
            walletId: wallet.id,
            hitCount: 3
        )
        let entityWithWallet = KeywordRuleEntity(from: ruleWithWallet, category: category, wallet: wallet)

        let ruleWithoutWallet = try KeywordRule(
            keyword: "xăng",
            categoryId: category.id,
            hitCount: 2
        )
        let entityWithoutWallet = KeywordRuleEntity(from: ruleWithoutWallet, category: category)

        context.insert(entityWithWallet)
        context.insert(entityWithoutWallet)
        try context.save()

        #expect(try entityWithWallet.toDomain() == ruleWithWallet)
        #expect(try entityWithoutWallet.toDomain() == ruleWithoutWallet)
    }

    @Test func throwsOnInvalidEnumRawValues() {
        let invalidCategory = CategoryEntity(
            id: UUID(),
            name: "Khác",
            typeRawValue: "UNKNOWN",
            icon: "tag",
            color: "#000000",
            isHidden: false,
            sortOrder: 0
        )
        #expect(throws: DataMappingError.invalidEnumRawValue(type: "CategoryType", rawValue: "UNKNOWN")) {
            _ = try invalidCategory.toDomain()
        }

        let wallet = WalletEntity(name: "Tiền mặt", icon: "banknote", color: "#1E7A4E")
        let invalidTxType = TransactionEntity(typeRawValue: "BAD_TYPE", amount: 50_000, wallet: wallet)
        #expect(throws: DataMappingError.invalidEnumRawValue(type: "TransactionType", rawValue: "BAD_TYPE")) {
            _ = try invalidTxType.toDomain()
        }

        let invalidTxSource = TransactionEntity(amount: 50_000, sourceRawValue: "SMS", wallet: wallet)
        #expect(throws: DataMappingError.invalidEnumRawValue(type: "TransactionSource", rawValue: "SMS")) {
            _ = try invalidTxSource.toDomain()
        }

        let invalidBudget = BudgetEntity(amount: 1_000_000, periodRawValue: "YEARLY")
        #expect(throws: DataMappingError.invalidEnumRawValue(type: "BudgetPeriod", rawValue: "YEARLY")) {
            _ = try invalidBudget.toDomain()
        }
    }

    @Test func throwsOnMissingRequiredRelationships() {
        let orphanTransaction = TransactionEntity(amount: 500_000, wallet: nil)
        #expect(throws: DataMappingError.missingRequiredRelationship("wallet")) {
            _ = try orphanTransaction.toDomain()
        }

        let orphanKeywordRule = KeywordRuleEntity(keyword: "grab", category: nil)
        #expect(throws: DataMappingError.missingRequiredRelationship("category")) {
            _ = try orphanKeywordRule.toDomain()
        }
    }

    @Test func appIdentifiersFormat() {
        #expect(!AppIdentifiers.bundleIdentifier.isEmpty)
        #expect(AppIdentifiers.appGroupIdentifier.hasPrefix("group."))
    }

    @Test func deletingCategoryCascadesBudgetsAndKeywordRules() throws {
        let wallet = WalletEntity(name: "wallet", initialBalance: 500_000, icon: "", color: "")

        let categoryA = CategoryEntity(
            id: UUID(), name: "categoryA", typeRawValue: "EXPENSE", icon: "", color: "", isHidden: false, sortOrder: 0)

        let categoryB = CategoryEntity(
            id: UUID(), name: "categoryB", typeRawValue: "EXPENSE", icon: "", color: "", isHidden: false, sortOrder: 1)

        let budgetA = BudgetEntity(amount: 500_000, category: categoryA)

        let ruleA = KeywordRuleEntity(keyword: "Pho", category: categoryA)

        let budgetB = BudgetEntity(amount: 200_000, category: categoryB)

        let transaction = TransactionEntity(amount: 100_000, wallet: wallet, category: categoryA)

        context.insert(wallet)
        context.insert(categoryA)
        context.insert(categoryB)
        context.insert(budgetA)
        context.insert(ruleA)
        context.insert(budgetB)
        context.insert(transaction)

        try context.save()

        context.delete(categoryA)
        try context.save()

        let budgets = try context.fetch(FetchDescriptor<BudgetEntity>())
        let rules = try context.fetch(FetchDescriptor<KeywordRuleEntity>())
        let transactions = try context.fetch(FetchDescriptor<TransactionEntity>())

        #expect(budgets.map(\.id) == [budgetB.id])
        #expect(rules.isEmpty)
        #expect(transactions.count == 1)
        #expect(transactions.first?.id == transaction.id)
    }
}
