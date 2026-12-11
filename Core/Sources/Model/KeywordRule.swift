//
//  KeywordRule.swift
//  Core
//
//  Created by Le Hung on 10/12/26.
//

import Foundation

public struct KeywordRule: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let keyword: String
    public let categoryId: UUID
    public let walletId: UUID?
    public let hitCount: Int

    public init(
        id: UUID = UUID(),
        keyword: String, categoryId: UUID,
        walletId: UUID? = nil,
        hitCount: Int = 1
    ) throws(DomainModelError) {
        guard !keyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw .emptyKeyword
        }

        guard hitCount >= 0 else {
            throw .negativeHitCount
        }

        self.id = id
        self.keyword = keyword
        self.categoryId = categoryId
        self.walletId = walletId
        self.hitCount = hitCount
    }
}
