//
//  DomainModelTests.swift
//  Core
//
//  Created by Le Hung on 10/12/26.
//

import Foundation
import Model
import Testing

@Suite("Money")
struct MoneyTests {
    @Test
    func moneyZero() {
        let zero: Money = .zero
        #expect(zero == 0)
    }

    @Test
    func prefixMoney() {
        let negativeMoney: Money = -2
        let positiveMoney: Money = 5
        let zero: Money = .zero
        #expect(-negativeMoney == 2)
        #expect(-positiveMoney == -5)
        #expect(-zero == 0)
    }

    @Test
    func sumMoney() {
        let items: [Money] = [0, -1, 6]
        let emptyItems: [Money] = []
        #expect(items.sum() == 5)
        #expect(emptyItems.sum() == .zero)
    }
}

@Suite("MonthStartDay")
struct MonthStartDayTests {
    @Test
    func defaultStartDay() {
        #expect(MonthStartDay.defaultDay.value == 1)
    }

    @Test(arguments: [1, 15, 28])
    func validMonthStartDay(_ value: Int) throws {
        let day = try MonthStartDay(value)
        #expect(day.value == value)
    }

    @Test(arguments: [0, -1, 29, 31])
    func invalidMonthStartDay(_ value: Int) {
        #expect(throws: DomainModelError.invalidMonthStartDay) {
            _ = try MonthStartDay(value)
        }
    }

    @Test
    func decodeValidStartDay() throws {
        let data = Data("25".utf8)
        let decoded = try JSONDecoder().decode(MonthStartDay.self, from: data)
        #expect(decoded.value == 25)
    }

    @Test
    func encodeStartDayAsSingleInteger() throws {
        let day = try MonthStartDay(15)
        let data = try JSONEncoder().encode(day)
        #expect(String(data: data, encoding: .utf8) == "15")
    }

    @Test(arguments: ["0", "-1", "29", "31"])
    func decodeInvalidStartDay(_ value: String) {
        let data = Data(value.utf8)
        #expect(throws: DomainModelError.invalidMonthStartDay) {
            _ = try JSONDecoder().decode(MonthStartDay.self, from: data)
        }
    }
}

@Suite("Wallet")
struct WalletTests {
    @Test
    func validCreateWallet() throws {
        let wallet = try Wallet(name: "Wallet 1", initialBalance: -500_000, icon: "banknote", color: "#1E7A4E")
        #expect(wallet.name == "Wallet 1")
        #expect(wallet.initialBalance == -500_000)
        #expect(wallet.aliases.isEmpty)
        #expect(!wallet.isArchived)
    }

    @Test(arguments: ["", "   ", "\n\t"])
    func invalidCreateWallet(_ name: String) {
        #expect(throws: DomainModelError.emptyName) {
            _ = try Wallet(name: name, icon: "banknote", color: "#1E7A4E")
        }
    }
}

@Suite("Category")
struct CategoryTests {
    @Test
    func validCreateCategory() throws {
        let custom = try Category(name: "Cà phê", type: .expense, icon: "cup.and.saucer", color: "#1E7A4E")
        #expect(custom.name == "Cà phê")
        #expect(custom.seedKey == nil)
        #expect(!custom.isHidden)
        #expect(custom.sortOrder == 0)

        let seeded = try Category(type: .income, icon: "briefcase", color: "#1E7A4E", seedKey: "salary")
        #expect(seeded.name.isEmpty)
        #expect(seeded.seedKey == "salary")

        let parentId = UUID()
        let child = try Category(
            name: "Trà sữa",
            type: .expense,
            parentId: parentId,
            icon: "cup.and.saucer",
            color: "#1E7A4E"
        )
        #expect(child.parentId == parentId)
    }

    @Test(arguments: [("", nil), ("   ", nil), ("", "   "), ("  ", "")])
    func invalidEmptyNameAndSeedKey(_ name: String, _ seedKey: String?) {
        #expect(throws: DomainModelError.emptyName) {
            _ = try Category(name: name, type: .expense, icon: "tag", color: "#1E7A4E", seedKey: seedKey)
        }
    }

    @Test
    func rejectsSelfParentCategory() {
        let id = UUID()
        #expect(throws: DomainModelError.selfParentCategory) {
            _ = try Category(
                id: id,
                name: "Ăn uống",
                type: .expense,
                parentId: id,
                icon: "fork.knife",
                color: "#1E7A4E"
            )
        }
    }
}

@Suite("Transaction")
struct TransactionTests {
    @Test
    func validCreateTransaction() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let walletA = UUID()
        let walletB = UUID()

        let expense = try Transaction(
            type: .expense,
            amount: 45_000,
            walletId: walletA,
            occurredAt: now,
            createdAt: now
        )
        #expect(expense.type == .expense)
        #expect(expense.toWalletId == nil)
        #expect(expense.source == .manual)
        #expect(expense.note.isEmpty)
        #expect(expense.createdAt == expense.updatedAt)

        let income = try Transaction(
            type: .income,
            amount: 15_000_000,
            walletId: walletA,
            occurredAt: now,
            createdAt: now
        )
        #expect(income.type == .income)
        #expect(income.toWalletId == nil)

        let transfer = try Transaction(
            type: .transfer,
            amount: 2_000_000,
            walletId: walletA,
            toWalletId: walletB,
            occurredAt: now,
            createdAt: now
        )
        #expect(transfer.type == .transfer)
        #expect(transfer.toWalletId == walletB)
    }

    @Test(arguments: [Money(0), Money(-50_000)])
    func nonPositiveAmountTransaction(_ value: Money) {
        #expect(throws: DomainModelError.nonPositiveAmount) {
            _ = try Transaction(
                type: .income,
                amount: value,
                walletId: UUID(),
                occurredAt: Date.now
            )
        }
    }

    @Test
    func invalidTransferTransaction() {
        #expect(throws: DomainModelError.missingTargetWallet) {
            _ = try Transaction(
                type: .transfer,
                amount: 20_000,
                walletId: UUID(),
                occurredAt: Date.now
            )
        }

        let sameId = UUID()
        #expect(throws: DomainModelError.sameSourceAndTargetWallet) {
            _ = try Transaction(
                type: .transfer,
                amount: 20_000,
                walletId: sameId,
                toWalletId: sameId,
                occurredAt: Date.now
            )
        }
    }

    @Test(arguments: [TransactionType.expense, TransactionType.income])
    func rejectsTargetWalletForNonTransfer(_ type: TransactionType) {
        #expect(throws: DomainModelError.unexpectedTargetWallet) {
            _ = try Transaction(
                type: type,
                amount: 20_000,
                walletId: UUID(),
                toWalletId: UUID(),
                occurredAt: Date.now
            )
        }
    }
}

@Suite("Budget")
struct BudgetTests {
    @Test
    func validCreateBudget() throws {
        let overall = try Budget(amount: 5_000_000)
        #expect(overall.categoryId == nil)
        #expect(overall.period == .monthly)

        let categoryId = UUID()
        let perCategory = try Budget(amount: 1_500_000, categoryId: categoryId)
        #expect(perCategory.categoryId == categoryId)
        #expect(perCategory.amount == 1_500_000)
    }

    @Test(arguments: [Money(0), Money(-100_000)])
    func rejectsNonPositiveBudgetAmount(_ amount: Money) {
        #expect(throws: DomainModelError.nonPositiveAmount) {
            _ = try Budget(amount: amount)
        }
    }
}

@Suite("KeywordRule")
struct KeywordRuleTests {
    @Test
    func validCreateKeywordRule() throws {
        let categoryId = UUID()
        let rule = try KeywordRule(keyword: "highlands", categoryId: categoryId)
        #expect(rule.keyword == "highlands")
        #expect(rule.hitCount == 1)
        #expect(rule.walletId == nil)

        let zeroHitRule = try KeywordRule(keyword: "grab", categoryId: categoryId, hitCount: 0)
        #expect(zeroHitRule.hitCount == 0)
    }

    @Test(arguments: ["", "   ", "\n\t"])
    func rejectsEmptyKeyword(_ keyword: String) {
        #expect(throws: DomainModelError.emptyKeyword) {
            _ = try KeywordRule(keyword: keyword, categoryId: UUID())
        }
    }

    @Test(arguments: [-1, -10])
    func rejectsNegativeHitCount(_ hitCount: Int) {
        #expect(throws: DomainModelError.negativeHitCount) {
            _ = try KeywordRule(keyword: "phở", categoryId: UUID(), hitCount: hitCount)
        }
    }
}

@Suite("DomainEnums")
struct DomainEnumsTests {
    @Test
    func categoryTypeRawValues() {
        #expect(CategoryType.allCases.map(\.rawValue) == ["EXPENSE", "INCOME"])
    }

    @Test
    func transactionSourceRawValues() {
        #expect(
            TransactionSource.allCases.map(\.rawValue) == [
                "MANUAL",
                "TEXT",
                "VOICE",
                "IMAGE",
                "RECURRING",
            ]
        )
    }

    @Test
    func budgetPeriodRawValues() {
        #expect(BudgetPeriod.allCases.map(\.rawValue) == ["MONTHLY"])
    }
}
