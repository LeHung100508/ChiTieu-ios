//
//  DomainEnums.swift
//  Core
//
//  Created by Le Hung on 9/12/26.
//

public enum CategoryType: String, Sendable, Hashable, Codable, CaseIterable {
    case expense = "EXPENSE"
    case income = "INCOME"
}

public enum TransactionSource: String, Sendable, Hashable, Codable, CaseIterable {
    case manual = "MANUAL"
    case text = "TEXT"
    case voice = "VOICE"
    case image = "IMAGE"
    case recurring = "RECURRING"
}

public enum BudgetPeriod: String, Sendable, Hashable, Codable, CaseIterable {
    case monthly = "MONTHLY"
}
