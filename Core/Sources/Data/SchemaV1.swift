//
//  SchemaV1.swift
//  Core
//
//  Created by Le Hung on 11/12/26.
//

import Foundation
import SwiftData

public enum SchemaV1: VersionedSchema {
    public static let versionIdentifier = Schema.Version(1, 0, 0)
    public static var models: [any PersistentModel.Type] {
        [
            WalletEntity.self,
            CategoryEntity.self,
            TransactionEntity.self,
            BudgetEntity.self,
            KeywordRuleEntity.self,
        ]
    }

    @Model public final class WalletEntity {
        #Index<WalletEntity>([\.id], [\.createdAt])
        public var id: UUID = UUID()
        public var name: String = ""
        public var initialBalance: Int64 = 0
        public var icon: String = ""
        public var color: String = ""
        public var aliases: [String] = []
        public var isArchived: Bool = false
        public var createdAt: Date = Date()
        @Relationship(deleteRule: .nullify, inverse: \TransactionEntity.wallet)
        public var outgoingTransactions: [TransactionEntity]?
        @Relationship(deleteRule: .nullify, inverse: \TransactionEntity.toWallet)
        public var incomingTransactions: [TransactionEntity]?
        @Relationship(deleteRule: .nullify, inverse: \KeywordRuleEntity.wallet)
        public var keywordRules: [KeywordRuleEntity]?

        public init(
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

    @Model public final class CategoryEntity {
        #Index<CategoryEntity>([\.id], [\.seedKey])
        public var id: UUID = UUID()
        public var name: String = ""
        public var typeRawValue: String = "EXPENSE"
        public var icon: String = ""
        public var color: String = ""
        public var isHidden: Bool = false
        public var sortOrder: Int = 0
        public var seedKey: String?
        public var parent: CategoryEntity?
        @Relationship(deleteRule: .nullify, inverse: \CategoryEntity.parent)
        public var children: [CategoryEntity]?
        @Relationship(deleteRule: .nullify, inverse: \TransactionEntity.category)
        public var transactions: [TransactionEntity]?
        @Relationship(deleteRule: .cascade, inverse: \BudgetEntity.category)
        public var budgets: [BudgetEntity]?
        @Relationship(deleteRule: .cascade, inverse: \KeywordRuleEntity.category)
        public var keywordRules: [KeywordRuleEntity]?

        public init(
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

    @Model public final class TransactionEntity {
        #Index<TransactionEntity>([\.id], [\.occurredAt], [\.deletedAt])
        public var id: UUID = UUID()
        public var typeRawValue: String = "EXPENSE"
        public var amount: Int64 = 0
        public var occurredAt: Date = Date()
        public var note: String = ""
        public var rawInput: String?
        public var sourceRawValue: String = "MANUAL"
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?
        public var wallet: WalletEntity?
        public var toWallet: WalletEntity?
        public var category: CategoryEntity?

        public init(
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

    @Model public final class BudgetEntity {
        #Index<BudgetEntity>([\.id])
        public var id: UUID = UUID()
        public var amount: Int64 = 0
        public var periodRawValue: String = "MONTHLY"
        public var category: CategoryEntity?

        public init(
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

    @Model public final class KeywordRuleEntity {
        #Index<KeywordRuleEntity>([\.id], [\.keyword])
        public var id: UUID = UUID()
        public var keyword: String = ""
        public var hitCount: Int = 1
        public var category: CategoryEntity?
        public var wallet: WalletEntity?

        public init(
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

public typealias WalletEntity = SchemaV1.WalletEntity
public typealias CategoryEntity = SchemaV1.CategoryEntity
public typealias TransactionEntity = SchemaV1.TransactionEntity
public typealias BudgetEntity = SchemaV1.BudgetEntity
public typealias KeywordRuleEntity = SchemaV1.KeywordRuleEntity
