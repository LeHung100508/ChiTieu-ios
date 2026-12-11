//
//  Category.swift
//  Core
//
//  Created by Le Hung on 9/12/26.
//

import Foundation

public struct Category: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let type: CategoryType
    public let parentId: UUID?
    public let icon: String
    public let color: String
    public let isHidden: Bool
    public let sortOrder: Int
    public let seedKey: String?

    public init(
        id: UUID = UUID(), name: String = "", type: CategoryType, parentId: UUID? = nil, icon: String, color: String,
        isHidden: Bool = false,
        sortOrder: Int = 0, seedKey: String? = nil
    ) throws(DomainModelError) {

        let isSeedKeyEmpty = seedKey?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true
        let isNameEmpty = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        guard !isNameEmpty || !isSeedKeyEmpty else {
            throw .emptyName
        }

        guard parentId != id else {
            throw .selfParentCategory
        }
        self.id = id
        self.name = name
        self.type = type
        self.parentId = parentId
        self.icon = icon
        self.color = color
        self.isHidden = isHidden
        self.sortOrder = sortOrder
        self.seedKey = seedKey
    }
}
