//
//  UserPreferencesRepository.swift
//  Core
//
//  Created by Le Hung on 20/12/26.
//

import Foundation
import Model
import os

private let logger = Logger(subsystem: AppIdentifiers.bundleIdentifier, category: "UserPreferences")

public protocol UserPreferencesRepository: Sendable {
    func fetchPreferences() async -> UserPreferences
    func observePreferences() async -> AsyncStream<UserPreferences>
    func setThemeMode(_ themeMode: AppThemeMode) async
    func setMonthStartDay(_ monthStartDay: MonthStartDay) async
    func setDefaultWalletId(_ walletId: UUID?) async
    func setHasCompletedOnboarding(_ completed: Bool) async
}

/// `@unchecked Sendable` an toàn vì `raw` là hằng bất biến và tài liệu Apple khẳng định
/// `UserDefaults` là thread-safe ("The UserDefaults type is thread-safe"):
/// https://developer.apple.com/documentation/foundation/userdefaults
private final class UserDefaultsBox: @unchecked Sendable {
    let raw: UserDefaults
    init(_ raw: UserDefaults) { self.raw = raw }
}

public actor UserDefaultsPreferencesRepository: UserPreferencesRepository {
    private enum Keys {
        static let themeMode = "userPreferences.themeMode"
        static let monthStartDay = "userPreferences.monthStartDay"
        static let defaultWalletId = "userPreferences.defaultWalletId"
        static let hasCompletedOnboarding = "userPreferences.hasCompletedOnboarding"
    }

    private let defaultsBox: UserDefaultsBox
    private var listeners: [UUID: AsyncStream<UserPreferences>.Continuation] = [:]

    public init(suiteName: String = AppIdentifiers.appGroupIdentifier) {
        if let sharedDefaults = UserDefaults(suiteName: suiteName) {
            self.defaultsBox = UserDefaultsBox(sharedDefaults)
        } else {
            logger.warning(
                "Không mở được UserDefaults cho App Group \(suiteName, privacy: .public); tạm dùng .standard."
            )
            self.defaultsBox = UserDefaultsBox(.standard)
        }
    }

    public init(defaults: UserDefaults) {
        self.defaultsBox = UserDefaultsBox(defaults)
    }

    public func fetchPreferences() -> UserPreferences {
        let defaults = defaultsBox.raw

        let themeMode =
            defaults.string(forKey: Keys.themeMode)
            .flatMap(AppThemeMode.init(rawValue:)) ?? .system

        let monthStartDay: MonthStartDay
        if defaults.object(forKey: Keys.monthStartDay) != nil {
            let rawDay = defaults.integer(forKey: Keys.monthStartDay)
            monthStartDay = (try? MonthStartDay(rawDay)) ?? .defaultDay
        } else {
            monthStartDay = .defaultDay
        }

        let defaultWalletId =
            defaults.string(forKey: Keys.defaultWalletId)
            .flatMap(UUID.init(uuidString:))

        let hasCompletedOnboarding = defaults.bool(forKey: Keys.hasCompletedOnboarding)

        return UserPreferences(
            themeMode: themeMode,
            monthStartDay: monthStartDay,
            defaultWalletId: defaultWalletId,
            hasCompletedOnboarding: hasCompletedOnboarding
        )
    }

    public func observePreferences() -> AsyncStream<UserPreferences> {
        let token = UUID()
        let (stream, continuation) = AsyncStream<UserPreferences>.makeStream(
            bufferingPolicy: .bufferingNewest(1)
        )
        listeners[token] = continuation
        continuation.yield(fetchPreferences())

        continuation.onTermination = { [weak self] _ in
            guard let self else { return }
            Task { await self.removeListener(id: token) }
        }
        return stream
    }

    public func setThemeMode(_ themeMode: AppThemeMode) {
        defaultsBox.raw.set(themeMode.rawValue, forKey: Keys.themeMode)
        notifyListeners()
    }

    public func setMonthStartDay(_ monthStartDay: MonthStartDay) {
        defaultsBox.raw.set(monthStartDay.value, forKey: Keys.monthStartDay)
        notifyListeners()
    }

    public func setDefaultWalletId(_ walletId: UUID?) {
        if let walletId {
            defaultsBox.raw.set(walletId.uuidString, forKey: Keys.defaultWalletId)
        } else {
            defaultsBox.raw.removeObject(forKey: Keys.defaultWalletId)
        }
        notifyListeners()
    }

    public func setHasCompletedOnboarding(_ completed: Bool) {
        defaultsBox.raw.set(completed, forKey: Keys.hasCompletedOnboarding)
        notifyListeners()
    }

    private func notifyListeners() {
        let snapshot = fetchPreferences()
        for continuation in listeners.values {
            continuation.yield(snapshot)
        }
    }

    private func removeListener(id: UUID) {
        listeners.removeValue(forKey: id)
    }
}
