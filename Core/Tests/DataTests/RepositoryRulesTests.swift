//
//  RepositoryRulesTests.swift
//  Core
//
//  Created by Le Hung on 19/12/26.
//

import Data
import Foundation
import Model
import Testing

private typealias DomainCategory = Model.Category

@Suite("RepositoryRules")
struct RepositoryRulesTests {
    @Test func uniqueWalletAliasesChecksSelfAndOtherWallets() throws {
        let duplicateInside = try Wallet(
            name: "Tiền mặt",
            icon: "banknote",
            color: "#1E7A4E",
            aliases: ["Tiền Đỏ", "tien do"]
        )
        #expect(throws: RepositoryError.duplicateWalletAlias(alias: "tien do")) {
            try RepositoryRules.validateUniqueWalletAliases(for: duplicateInside, existingWallets: [])
        }

        let cash = try Wallet(name: "Tiền mặt", icon: "banknote", color: "#1E7A4E", aliases: ["Ví Đỏ"])
        // Cập nhật chính ví đó với bí danh cũ phải hợp lệ.
        try RepositoryRules.validateUniqueWalletAliases(for: cash, existingWallets: [cash])

        let other = try Wallet(name: "Vietcombank", icon: "creditcard", color: "#2563EB", aliases: ["tien mat"])
        #expect(throws: RepositoryError.duplicateWalletAlias(alias: "tien mat")) {
            try RepositoryRules.validateUniqueWalletAliases(for: other, existingWallets: [cash])
        }
    }

    @Test func categoryParentAllowsSingleLevelSameTypeOnly() throws {
        let rootExpense = try DomainCategory(name: "Ăn uống", type: .expense, icon: "fork.knife", color: "#1E7A4E")
        let childExpense = try DomainCategory(
            name: "Cà phê", type: .expense, parentId: rootExpense.id, icon: "cup.and.saucer", color: "#1E7A4E"
        )
        try RepositoryRules.validateCategoryParent(for: childExpense, parent: rootExpense)

        #expect(throws: RepositoryError.categoryNotFound(rootExpense.id)) {
            try RepositoryRules.validateCategoryParent(for: childExpense, parent: nil)
        }

        let grandchild = try DomainCategory(
            name: "Bạc xỉu", type: .expense, parentId: childExpense.id, icon: "cup.and.saucer", color: "#1E7A4E"
        )
        #expect(throws: RepositoryError.invalidCategoryParent(categoryId: childExpense.id)) {
            try RepositoryRules.validateCategoryParent(for: grandchild, parent: childExpense)
        }

        let mismatched = try DomainCategory(
            name: "Thưởng ăn", type: .income, parentId: rootExpense.id, icon: "gift", color: "#059669"
        )
        #expect(throws: RepositoryError.invalidCategoryParent(categoryId: rootExpense.id)) {
            try RepositoryRules.validateCategoryParent(for: mismatched, parent: rootExpense)
        }
    }

    @Test func categoryTypeImmutableAndDeletionGuards() {
        let id = UUID()
        try? RepositoryRules.validateCategoryTypeImmutable(
            existingType: .expense,
            updatedType: .expense,
            categoryId: id
        )
        #expect(throws: RepositoryError.cannotChangeCategoryType(categoryId: id)) {
            try RepositoryRules.validateCategoryTypeImmutable(
                existingType: .expense,
                updatedType: .income,
                categoryId: id
            )
        }

        #expect(throws: RepositoryError.categoryHasChildren(categoryId: id)) {
            try RepositoryRules.validateCategoryDeletion(categoryId: id, hasChildren: true, hasTransactions: false)
        }
        #expect(throws: RepositoryError.categoryHasTransactions(categoryId: id)) {
            try RepositoryRules.validateCategoryDeletion(categoryId: id, hasChildren: false, hasTransactions: true)
        }
    }
}
