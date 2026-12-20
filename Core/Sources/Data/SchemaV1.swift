//
//  SchemaV1.swift
//  Core
//
//  Created by Le Hung on 11/12/26.
//

import Foundation
import SwiftData

enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] {
        [
            WalletEntity.self,
            CategoryEntity.self,
            TransactionEntity.self,
            BudgetEntity.self,
            KeywordRuleEntity.self,
        ]
    }

    @Model final class WalletEntity {
        #Index<WalletEntity>([\.id], [\.createdAt])
        var id: UUID = UUID()
        var name: String = ""
        var initialBalance: Int64 = 0
        var icon: String = ""
        var color: String = ""
        var aliases: [String] = []
        var isArchived: Bool = false
        var createdAt: Date = Date()
        @Relationship(deleteRule: .nullify, inverse: \TransactionEntity.wallet)
        var outgoingTransactions: [TransactionEntity]?
        @Relationship(deleteRule: .nullify, inverse: \TransactionEntity.toWallet)
        var incomingTransactions: [TransactionEntity]?
        @Relationship(deleteRule: .nullify, inverse: \KeywordRuleEntity.wallet)
        var keywordRules: [KeywordRuleEntity]?

        init(
            id: UUID = UUID(),
            name: String,
            initialBalance: Int64 = 0,
            icon: String,
            color: String,
            aliases: [String] = [],
            isArchived: Bool = false,
            createdAt: Date = Date()
        ) {
            self.id = id
            self.name = name
            self.initialBalance = initialBalance
            self.icon = icon
            self.color = color
            self.aliases = aliases
            self.isArchived = isArchived
            self.createdAt = createdAt
        }
    }

    @Model final class CategoryEntity {
        #Index<CategoryEntity>([\.id], [\.seedKey])
        var id: UUID = UUID()
        var name: String = ""
        var typeRawValue: String = "EXPENSE"
        var icon: String = ""
        var color: String = ""
        var isHidden: Bool = false
        var sortOrder: Int = 0
        var seedKey: String?
        var parent: CategoryEntity?
        @Relationship(deleteRule: .nullify, inverse: \CategoryEntity.parent)
        var children: [CategoryEntity]?
        @Relationship(deleteRule: .nullify, inverse: \TransactionEntity.category)
        var transactions: [TransactionEntity]?
        @Relationship(deleteRule: .cascade, inverse: \BudgetEntity.category)
        var budgets: [BudgetEntity]?
        @Relationship(deleteRule: .cascade, inverse: \KeywordRuleEntity.category)
        var keywordRules: [KeywordRuleEntity]?

        init(
            id: UUID = UUID(), name: String = "", typeRawValue: String = "EXPENSE", icon: String, color: String,
            isHidden: Bool = false, sortOrder: Int = 0,
            seedKey: String? = nil, parent: CategoryEntity? = nil, children: [CategoryEntity]? = nil
        ) {
            self.id = id
            self.name = name
            self.typeRawValue = typeRawValue
            self.icon = icon
            self.color = color
            self.isHidden = isHidden
            self.sortOrder = sortOrder
            self.seedKey = seedKey
            self.parent = parent
            self.children = children
        }
    }

    @Model final class TransactionEntity {
        #Index<TransactionEntity>([\.id], [\.occurredAt], [\.deletedAt])
        var id: UUID = UUID()
        var typeRawValue: String = "EXPENSE"
        var amount: Int64 = 0
        var occurredAt: Date = Date()
        var note: String = ""
        var rawInput: String?
        var sourceRawValue: String = "MANUAL"
        var createdAt: Date = Date()
        var updatedAt: Date = Date()
        var deletedAt: Date?
        var wallet: WalletEntity?
        var toWallet: WalletEntity?
        var category: CategoryEntity?

        init(
            id: UUID = UUID(),
            typeRawValue: String = "EXPENSE",
            amount: Int64 = 0,
            occurredAt: Date = Date(),
            note: String = "",
            rawInput: String? = nil,
            sourceRawValue: String = "MANUAL",
            createdAt: Date = Date(),
            updatedAt: Date? = nil,
            deletedAt: Date? = nil,
            wallet: WalletEntity? = nil,
            toWallet: WalletEntity? = nil,
            category: CategoryEntity? = nil
        ) {
            self.id = id
            self.typeRawValue = typeRawValue
            self.amount = amount
            self.occurredAt = occurredAt
            self.note = note
            self.rawInput = rawInput
            self.sourceRawValue = sourceRawValue
            self.createdAt = createdAt
            self.updatedAt = updatedAt ?? createdAt
            self.deletedAt = deletedAt
            self.wallet = wallet
            self.toWallet = toWallet
            self.category = category
        }
    }

    @Model final class BudgetEntity {
        #Index<BudgetEntity>([\.id])
        var id: UUID = UUID()
        var amount: Int64 = 0
        var periodRawValue: String = "MONTHLY"
        var category: CategoryEntity?

        init(
            id: UUID = UUID(),
            amount: Int64 = 0,
            periodRawValue: String = "MONTHLY",
            category: CategoryEntity? = nil
        ) {
            self.id = id
            self.amount = amount
            self.periodRawValue = periodRawValue
            self.category = category
        }
    }

    @Model final class KeywordRuleEntity {
        #Index<KeywordRuleEntity>([\.id], [\.keyword])
        var id: UUID = UUID()
        var keyword: String = ""
        var hitCount: Int = 1
        var category: CategoryEntity?
        var wallet: WalletEntity?

        init(
            id: UUID = UUID(),
            keyword: String = "",
            hitCount: Int = 1,
            category: CategoryEntity? = nil,
            wallet: WalletEntity? = nil
        ) {
            self.id = id
            self.keyword = keyword
            self.hitCount = hitCount
            self.category = category
            self.wallet = wallet
        }
    }
}

typealias WalletEntity = SchemaV1.WalletEntity
typealias CategoryEntity = SchemaV1.CategoryEntity
typealias TransactionEntity = SchemaV1.TransactionEntity
typealias BudgetEntity = SchemaV1.BudgetEntity
typealias KeywordRuleEntity = SchemaV1.KeywordRuleEntity
