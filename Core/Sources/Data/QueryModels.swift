//
//  QueryModels.swift
//  Core
//
//  Created by Le Hung on 13/12/26.
//

import Foundation
import Model

public struct WalletWithBalance: Sendable, Hashable, Identifiable {
    public var id: UUID { wallet.id }
    public let wallet: Wallet
    public let balance: Money

    public init(wallet: Wallet, balance: Money) {
        self.wallet = wallet
        self.balance = balance
    }
}

public struct CategoryNode: Sendable, Hashable, Identifiable {
    public var id: UUID { category.id }
    public let category: Model.Category
    public let children: [Model.Category]

    public init(category: Model.Category, children: [Model.Category] = []) {
        self.category = category
        self.children = children
    }
}

public struct CategoryTotal: Sendable, Hashable, Identifiable {
    public var id: UUID { categoryId }
    public let categoryId: UUID
    public let directTotal: Money
    public let total: Money

    public init(categoryId: UUID, directTotal: Money, total: Money) {
        self.categoryId = categoryId
        self.directTotal = directTotal
        self.total = total
    }
}
