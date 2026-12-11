//
//  Budget.swift
//  Core
//
//  Created by Le Hung on 10/12/26.
//

import Foundation

public struct Budget: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let amount: Money
    public let categoryId: UUID?
    public let period: BudgetPeriod

    public init(
        id: UUID = UUID(),
        amount: Money,
        categoryId: UUID? = nil,
        period: BudgetPeriod = .monthly
    ) throws(DomainModelError) {
        guard amount > .zero else {
            throw .nonPositiveAmount
        }

        self.id = id
        self.amount = amount
        self.categoryId = categoryId
        self.period = period
    }
}
