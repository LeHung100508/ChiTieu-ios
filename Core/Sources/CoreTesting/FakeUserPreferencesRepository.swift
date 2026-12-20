//
//  FakeUserPreferencesRepository.swift
//  Core
//
//  Created by Le Hung on 20/12/26.
//

import Data
import Foundation
import Model

public actor FakeUserPreferencesRepository: UserPreferencesRepository {
    private var preferences: UserPreferences
    private var listeners: [UUID: AsyncStream<UserPreferences>.Continuation] = [:]

    public init(initial: UserPreferences = .default) {
        self.preferences = initial
    }

    public func fetchPreferences() -> UserPreferences {
        preferences
    }

    public func observePreferences() -> AsyncStream<UserPreferences> {
        let token = UUID()
        let (stream, continuation) = AsyncStream<UserPreferences>.makeStream(
            bufferingPolicy: .bufferingNewest(1)
        )
        listeners[token] = continuation
        continuation.yield(preferences)

        continuation.onTermination = { [weak self] _ in
            guard let self else { return }
            Task { await self.removeListener(id: token) }
        }
        return stream
    }

    public func setThemeMode(_ themeMode: AppThemeMode) {
        preferences = UserPreferences(
            themeMode: themeMode,
            monthStartDay: preferences.monthStartDay,
            defaultWalletId: preferences.defaultWalletId,
            hasCompletedOnboarding: preferences.hasCompletedOnboarding
        )
        notifyListeners()
    }

    public func setMonthStartDay(_ monthStartDay: MonthStartDay) {
        preferences = UserPreferences(
            themeMode: preferences.themeMode,
            monthStartDay: monthStartDay,
            defaultWalletId: preferences.defaultWalletId,
            hasCompletedOnboarding: preferences.hasCompletedOnboarding
        )
        notifyListeners()
    }

    public func setDefaultWalletId(_ walletId: UUID?) {
        preferences = UserPreferences(
            themeMode: preferences.themeMode,
            monthStartDay: preferences.monthStartDay,
            defaultWalletId: walletId,
            hasCompletedOnboarding: preferences.hasCompletedOnboarding
        )
        notifyListeners()
    }

    public func setHasCompletedOnboarding(_ completed: Bool) {
        preferences = UserPreferences(
            themeMode: preferences.themeMode,
            monthStartDay: preferences.monthStartDay,
            defaultWalletId: preferences.defaultWalletId,
            hasCompletedOnboarding: completed
        )
        notifyListeners()
    }

    private func notifyListeners() {
        for continuation in listeners.values {
            continuation.yield(preferences)
        }
    }

    private func removeListener(id: UUID) {
        listeners.removeValue(forKey: id)
    }
}
