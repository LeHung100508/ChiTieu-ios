//
//  UserPreferencesRepositoryTests.swift
//  Core
//
//  Created by Le Hung on 20/12/26.
//

import Data
import Foundation
import Model
import Testing

@Suite("UserPreferencesRepository")
struct UserPreferencesRepositoryTests {
    private func makeIsolatedSuiteName() -> String {
        "hung.lct.chitieu.tests.prefs.\(UUID().uuidString)"
    }

    @Test func returnsDefaultValuesWhenEmpty() async {
        let suiteName = makeIsolatedSuiteName()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }

        let repository = UserDefaultsPreferencesRepository(suiteName: suiteName)
        let preferences = await repository.fetchPreferences()

        #expect(preferences == .default)
        #expect(preferences.themeMode == .system)
        #expect(preferences.monthStartDay.value == 1)
        #expect(preferences.defaultWalletId == nil)
        #expect(!preferences.hasCompletedOnboarding)
    }

    @Test func persistsValuesAndEmitsStreamUpdates() async throws {
        let suiteName = makeIsolatedSuiteName()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }

        let repository = UserDefaultsPreferencesRepository(suiteName: suiteName)
        let stream = await repository.observePreferences()
        var iterator = stream.makeAsyncIterator()

        let initial = try #require(await iterator.next())
        #expect(initial == .default)

        await repository.setThemeMode(.dark)
        let afterTheme = try #require(await iterator.next())
        #expect(afterTheme.themeMode == .dark)

        let day15 = try MonthStartDay(15)
        await repository.setMonthStartDay(day15)
        let afterDay = try #require(await iterator.next())
        #expect(afterDay.monthStartDay == day15)

        let walletId = UUID()
        await repository.setDefaultWalletId(walletId)
        let afterWallet = try #require(await iterator.next())
        #expect(afterWallet.defaultWalletId == walletId)

        await repository.setHasCompletedOnboarding(true)
        let afterOnboarding = try #require(await iterator.next())
        #expect(afterOnboarding.hasCompletedOnboarding)

        // Mở một instance mới cùng suiteName để kiểm chứng dữ liệu đã ghi xuống UserDefaults thật.
        let reloadedRepository = UserDefaultsPreferencesRepository(suiteName: suiteName)
        let reloaded = await reloadedRepository.fetchPreferences()
        #expect(reloaded == afterOnboarding)

        await repository.setDefaultWalletId(nil)
        let afterClearWallet = try #require(await iterator.next())
        #expect(afterClearWallet.defaultWalletId == nil)
    }

    @Test func fallsBackSafelyWhenStoredDataIsCorrupted() async throws {
        let suiteName = makeIsolatedSuiteName()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }

        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.set("UNKNOWN_THEME", forKey: "userPreferences.themeMode")
        defaults.set(99, forKey: "userPreferences.monthStartDay")
        defaults.set("not-a-valid-uuid", forKey: "userPreferences.defaultWalletId")

        let repository = UserDefaultsPreferencesRepository(suiteName: suiteName)
        let preferences = await repository.fetchPreferences()
        #expect(preferences.themeMode == .system)
        #expect(preferences.monthStartDay.value == 1)
        #expect(preferences.defaultWalletId == nil)

        defaults.set(0, forKey: "userPreferences.monthStartDay")
        let afterZeroDay = await repository.fetchPreferences()
        #expect(afterZeroDay.monthStartDay.value == 1)
    }
}
