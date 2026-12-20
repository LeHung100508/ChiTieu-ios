//
//  UserPreferences.swift
//  Core
//
//  Created by Le Hung on 20/12/26.
//

import Foundation

public enum AppThemeMode: String, Sendable, Hashable, Codable, CaseIterable {
    case system = "SYSTEM"
    case light = "LIGHT"
    case dark = "DARK"
}

public struct UserPreferences: Sendable, Hashable, Codable {
    public let themeMode: AppThemeMode
    public let monthStartDay: MonthStartDay
    public let defaultWalletId: UUID?
    public let hasCompletedOnboarding: Bool

    public init(
        themeMode: AppThemeMode = .system,
        monthStartDay: MonthStartDay = .defaultDay,
        defaultWalletId: UUID? = nil,
        hasCompletedOnboarding: Bool = false
    ) {
        self.themeMode = themeMode
        self.monthStartDay = monthStartDay
        self.defaultWalletId = defaultWalletId
        self.hasCompletedOnboarding = hasCompletedOnboarding
    }
}

extension UserPreferences {
    public static let `default` = UserPreferences()
}
