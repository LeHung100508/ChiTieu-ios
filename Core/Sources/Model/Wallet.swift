//
//  Wallet.swift
//  Core
//
//  Created by Le Hung on 9/12/26.
//

import Foundation

public struct Wallet: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let initialBalance: Money
    public let icon: String
    public let color: String
    public let aliases: [String]
    public let isArchived: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        initialBalance: Money = .zero,
        icon: String,
        color: String,
        aliases: [String] = [],
        isArchived: Bool = false
    ) throws(DomainModelError) {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw .emptyName
        }
        self.id = id
        self.name = name
        self.initialBalance = initialBalance
        self.icon = icon
        self.color = color
        self.aliases = aliases
        self.isArchived = isArchived
    }
}
