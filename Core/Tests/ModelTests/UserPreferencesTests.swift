//
//  UserPreferencesTests.swift
//  Core
//
//  Created by Le Hung on 20/12/26.
//

import Foundation
import Model
import Testing

@Suite("UserPreferences")
struct UserPreferencesTests {
    @Test func defaultValues() {
        let userPrefs = UserPreferences.default
        #expect(userPrefs.themeMode == .system)
        #expect(userPrefs.monthStartDay.value == 1)
        #expect(userPrefs.defaultWalletId == nil)
        #expect(!userPrefs.hasCompletedOnboarding)
    }

    @Test func themeModeRawValues() {
        #expect(AppThemeMode.allCases.count == 3)
        #expect(AppThemeMode.system.rawValue == "SYSTEM")
        #expect(AppThemeMode.light.rawValue == "LIGHT")
        #expect(AppThemeMode.dark.rawValue == "DARK")
    }

    @Test func customValuesAndMonthStartDayBounds() throws {
        let day15 = try MonthStartDay(15)
        let walletId = UUID()
        let custom = UserPreferences(
            themeMode: .dark,
            monthStartDay: day15,
            defaultWalletId: walletId,
            hasCompletedOnboarding: true
        )
        #expect(custom.themeMode == .dark)
        #expect(custom.monthStartDay == day15)
        #expect(custom.defaultWalletId == walletId)
        #expect(custom.hasCompletedOnboarding)

        #expect(throws: DomainModelError.invalidMonthStartDay) {
            _ = try MonthStartDay(0)
        }

        #expect(throws: DomainModelError.invalidMonthStartDay) {
            _ = try MonthStartDay(29)
        }
    }
}
