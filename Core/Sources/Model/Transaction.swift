//
//  Transaction.swift
//  Core
//
//  Created by Le Hung on 10/12/26.
//

import Foundation

public struct Transaction: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let type: TransactionType
    public let amount: Money
    public let walletId: UUID
    public let toWalletId: UUID?
    public let categoryId: UUID?
    public let occurredAt: Date
    public let note: String
    public let rawInput: String?
    public let source: TransactionSource
    public let createdAt: Date
    public let updatedAt: Date

    public init(
        id: UUID = UUID(), type: TransactionType, amount: Money, walletId: UUID, toWalletId: UUID? = nil,
        categoryId: UUID? = nil, occurredAt: Date, note: String = "", rawInput: String? = nil,
        source: TransactionSource = .manual, createdAt: Date = Date(), updatedAt: Date? = nil
    ) throws(DomainModelError) {
        guard amount > .zero else {
            throw .nonPositiveAmount
        }

        switch type {
        case .transfer:
            guard let toWalletId else {
                throw .missingTargetWallet
            }

            guard toWalletId != walletId else {
                throw .sameSourceAndTargetWallet
            }

        case .expense, .income:
            guard toWalletId == nil else {
                throw .unexpectedTargetWallet
            }
        }

        self.id = id
        self.type = type
        self.amount = amount
        self.walletId = walletId
        self.toWalletId = toWalletId
        self.categoryId = categoryId
        self.occurredAt = occurredAt
        self.note = note
        self.rawInput = rawInput
        self.source = source
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
    }
}
