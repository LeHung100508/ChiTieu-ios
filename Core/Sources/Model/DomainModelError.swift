//
//  DomainModelError.swift
//  Core
//
//  Created by Le Hung on 9/12/26.
//

public enum DomainModelError: Error, Equatable, Sendable {
    case emptyName
    case nonPositiveAmount
    case missingTargetWallet
    case sameSourceAndTargetWallet
    case unexpectedTargetWallet
    case selfParentCategory
    case invalidMonthStartDay
    case emptyKeyword
    case negativeHitCount
}
