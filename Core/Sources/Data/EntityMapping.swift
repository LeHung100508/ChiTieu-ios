//
//  EntityMapping.swift
//  Core
//
//  Created by Le Hung on 11/12/26.
//

import Foundation
import Model

public enum DataMappingError: Error, Equatable, Sendable {
    case invalidEnumRawValue(type: String, rawValue: String)
    case missingRequiredRelationship(String)
}

extension WalletEntity {
    public convenience init(from domain: Wallet, createdAt: Date = Date()) {
        self.init(
            id: domain.id,
            name: domain.name,
            initialBalance: domain.initialBalance.amount,
            icon: domain.icon,
            color: domain.color,
            aliases: domain.aliases,
            isArchived: domain.isArchived,
            createdAt: createdAt
        )
    }

    public func toDomain() throws -> Wallet {
        try Wallet(
            id: id,
            name: name,
            initialBalance: Money(initialBalance),
            icon: icon,
            color: color,
            aliases: aliases,
            isArchived: isArchived)
    }
}

extension CategoryEntity {
    public convenience init(from domain: Model.Category, parent: CategoryEntity? = nil) {
        self.init(
            id: domain.id,
            name: domain.name,
            typeRawValue: domain.type.rawValue,
            icon: domain.icon,
            color: domain.color,
            isHidden: domain.isHidden,
            sortOrder: domain.sortOrder,
            seedKey: domain.seedKey,
            parent: parent)
    }

    public func toDomain() throws -> Model.Category {
        guard let cateType = CategoryType(rawValue: typeRawValue) else {
            throw DataMappingError.invalidEnumRawValue(
                type: String(describing: CategoryType.self), rawValue: typeRawValue)
        }

        return try Model.Category(
            id: id,
            name: name,
            type: cateType,
            parentId: parent?.id,
            icon: icon,
            color: color,
            isHidden: isHidden,
            sortOrder: sortOrder,
            seedKey: seedKey
        )
    }
}

extension TransactionEntity {
    public convenience init(
        from domain: Transaction,
        wallet: WalletEntity,
        toWallet: WalletEntity? = nil,
        category: CategoryEntity? = nil,
        deletedAt: Date? = nil
    ) {
        self.init(
            id: domain.id,
            typeRawValue: domain.type.rawValue,
            amount: domain.amount.amount,
            occurredAt: domain.occurredAt,
            note: domain.note,
            rawInput: domain.rawInput,
            sourceRawValue: domain.source.rawValue,
            createdAt: domain.createdAt,
            updatedAt: domain.updatedAt,
            deletedAt: deletedAt,
            wallet: wallet,
            toWallet: toWallet,
            category: category
        )
    }

    public func toDomain() throws -> Transaction {
        guard let transactionType = TransactionType(rawValue: typeRawValue) else {
            throw DataMappingError.invalidEnumRawValue(
                type: String(describing: TransactionType.self),
                rawValue: typeRawValue
            )
        }
        guard let source = TransactionSource(rawValue: sourceRawValue) else {
            throw DataMappingError.invalidEnumRawValue(
                type: String(describing: TransactionSource.self),
                rawValue: sourceRawValue
            )
        }
        guard let walletId = wallet?.id else {
            throw DataMappingError.missingRequiredRelationship("wallet")
        }

        return try Transaction(
            id: id,
            type: transactionType,
            amount: Money(amount),
            walletId: walletId,
            toWalletId: toWallet?.id,
            categoryId: category?.id,
            occurredAt: occurredAt,
            note: note,
            rawInput: rawInput,
            source: source,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

extension BudgetEntity {
    public convenience init(from domain: Budget, category: CategoryEntity? = nil) {
        self.init(
            id: domain.id,
            amount: domain.amount.amount,
            periodRawValue: domain.period.rawValue,
            category: category
        )
    }

    public func toDomain() throws -> Budget {
        guard let period = BudgetPeriod(rawValue: periodRawValue) else {
            throw DataMappingError.invalidEnumRawValue(
                type: String(describing: BudgetPeriod.self),
                rawValue: periodRawValue
            )
        }

        return try Budget(
            id: id,
            amount: Money(amount),
            categoryId: category?.id,
            period: period
        )
    }
}

extension KeywordRuleEntity {
    public convenience init(
        from domain: KeywordRule,
        category: CategoryEntity,
        wallet: WalletEntity? = nil
    ) {
        self.init(
            id: domain.id,
            keyword: domain.keyword,
            hitCount: domain.hitCount,
            category: category,
            wallet: wallet
        )
    }

    public func toDomain() throws -> KeywordRule {
        guard let categoryId = category?.id else {
            throw DataMappingError.missingRequiredRelationship("category")
        }

        return try KeywordRule(
            id: id,
            keyword: keyword,
            categoryId: categoryId,
            walletId: wallet?.id,
            hitCount: hitCount
        )
    }
}
