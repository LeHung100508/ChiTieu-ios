//
//  CategorySeeder.swift
//  Core
//
//  Created by Le Hung on 17/12/26.
//

import Foundation
import SwiftData
import os

private let logger = Logger(subsystem: AppIdentifiers.bundleIdentifier, category: "CategorySeeder")

/// Cờ đánh dấu đã nạp bộ danh mục mặc định (bọc sau protocol để unit test tiêm bản giả trong bộ nhớ).
public protocol CategorySeedFlag: Sendable {
    var hasSeededDefaultCategories: Bool { get }
    func markDefaultCategoriesSeeded()
}

/// Lưu cờ đã seed trong `UserDefaults` của App Group (có thể gộp vào `UserPreferences` ở iS1-08).
///
/// `@unchecked Sendable` an toàn vì `defaults` và `key` là hằng `let` bất biến, và tài liệu Apple khẳng định
/// `UserDefaults` là thread-safe: https://developer.apple.com/documentation/foundation/userdefaults
public final class UserDefaultsCategorySeedFlag: CategorySeedFlag, @unchecked Sendable {
    public static let defaultKey = "hasSeededDefaultCategories"

    private let defaults: UserDefaults
    private let key: String

    public init(
        suiteName: String = AppIdentifiers.appGroupIdentifier,
        key: String = defaultKey
    ) {
        if let sharedDefaults = UserDefaults(suiteName: suiteName) {
            self.defaults = sharedDefaults
        } else {
            logger.warning(
                "Không mở được UserDefaults cho App Group \(suiteName, privacy: .public); tạm dùng .standard."
            )
            self.defaults = .standard
        }
        self.key = key
    }

    public init(defaults: UserDefaults, key: String = defaultKey) {
        self.defaults = defaults
        self.key = key
    }

    public var hasSeededDefaultCategories: Bool {
        defaults.bool(forKey: key)
    }

    public func markDefaultCategoriesSeeded() {
        defaults.set(true, forKey: key)
    }
}

/// Nạp 18 danh mục mặc định đúng một lần khi người dùng mở app lần đầu.
public enum CategorySeeder {
    /// Nạp 18 danh mục mặc định nếu cờ `hasSeededDefaultCategories` đang là `false`.
    /// Trả về `true` nếu vừa thực hiện nạp, `false` nếu đã nạp từ trước.
    @discardableResult
    public static func seedIfNeeded(
        in context: ModelContext,
        flag: any CategorySeedFlag
    ) throws -> Bool {
        guard !flag.hasSeededDefaultCategories else { return false }

        for seed in DefaultCategories.all {
            context.insert(seed.makeEntity())
        }
        try context.save()
        // Chỉ bật cờ sau khi save() thành công để lần mở sau vẫn thử lại được nếu lưu lỗi.
        flag.markDefaultCategoriesSeeded()
        return true
    }
}
