//
//  DefaultCategories.swift
//  Core
//
//  Created by Le Hung on 17/12/26.
//

import Foundation
import Model

/// Bản mô tả bất biến của một danh mục mặc định dùng để seed vào SwiftData.
public struct DefaultCategorySeed: Sendable, Hashable {
    public let seedKey: String
    public let type: CategoryType
    public let icon: String
    public let color: String
    public let sortOrder: Int

    public init(
        seedKey: String,
        type: CategoryType,
        icon: String,
        color: String,
        sortOrder: Int
    ) {
        self.seedKey = seedKey
        self.type = type
        self.icon = icon
        self.color = color
        self.sortOrder = sortOrder
    }

    /// Tạo thực thể SwiftData mới với `name` rỗng để tên hiển thị luôn lấy từ String Catalog theo `seedKey`.
    public func makeEntity() -> CategoryEntity {
        CategoryEntity(
            name: "",
            typeRawValue: type.rawValue,
            icon: icon,
            color: color,
            isHidden: false,
            sortOrder: sortOrder,
            seedKey: seedKey
        )
    }
}

/// Bộ 18 danh mục mặc định (13 chi, 5 thu) khớp 1-1 với từ điển parser và hàm tra tên hiển thị đa ngôn ngữ.
public enum DefaultCategories {
    public static let expense: [DefaultCategorySeed] = [
        DefaultCategorySeed(seedKey: "food_dining", type: .expense, icon: "fork.knife", color: "#1E7A4E", sortOrder: 0),
        DefaultCategorySeed(seedKey: "groceries", type: .expense, icon: "cart.fill", color: "#00796B", sortOrder: 1),
        DefaultCategorySeed(
            seedKey: "transportation",
            type: .expense,
            icon: "car.fill",
            color: "#0062CC",
            sortOrder: 2
        ),
        DefaultCategorySeed(seedKey: "shopping", type: .expense, icon: "bag.fill", color: "#8944AB", sortOrder: 3),
        DefaultCategorySeed(seedKey: "bills", type: .expense, icon: "bolt.fill", color: "#B25000", sortOrder: 4),
        DefaultCategorySeed(seedKey: "housing", type: .expense, icon: "house.fill", color: "#6D4C41", sortOrder: 5),
        DefaultCategorySeed(
            seedKey: "entertainment", type: .expense, icon: "film.fill", color: "#C2185B", sortOrder: 6),
        DefaultCategorySeed(seedKey: "health", type: .expense, icon: "heart.fill", color: "#C93400", sortOrder: 7),
        DefaultCategorySeed(seedKey: "education", type: .expense, icon: "book.fill", color: "#1565C0", sortOrder: 8),
        DefaultCategorySeed(
            seedKey: "family",
            type: .expense,
            icon: "figure.2.and.child.holdinghands",
            color: "#AD1457",
            sortOrder: 9
        ),
        DefaultCategorySeed(seedKey: "pets", type: .expense, icon: "pawprint.fill", color: "#00838F", sortOrder: 10),
        DefaultCategorySeed(seedKey: "personal", type: .expense, icon: "sparkles", color: "#5E35B1", sortOrder: 11),
        DefaultCategorySeed(
            seedKey: "other_expense",
            type: .expense,
            icon: "ellipsis.circle.fill",
            color: "#636366",
            sortOrder: 12
        ),
    ]

    public static let income: [DefaultCategorySeed] = [
        DefaultCategorySeed(
            seedKey: "income_salary",
            type: .income,
            icon: "banknote.fill",
            color: "#1E7A4E",
            sortOrder: 0
        ),
        DefaultCategorySeed(seedKey: "income_bonus", type: .income, icon: "star.fill", color: "#B25000", sortOrder: 1),
        DefaultCategorySeed(seedKey: "income_gift", type: .income, icon: "gift.fill", color: "#C2185B", sortOrder: 2),
        DefaultCategorySeed(
            seedKey: "income_investment",
            type: .income,
            icon: "chart.line.uptrend.xyaxis",
            color: "#0062CC",
            sortOrder: 3
        ),
        DefaultCategorySeed(
            seedKey: "other_income",
            type: .income,
            icon: "plus.circle.fill",
            color: "#636366",
            sortOrder: 4
        ),
    ]

    public static let all: [DefaultCategorySeed] = expense + income

    // Tập seedKey hợp lệ lấy trực tiếp từ `all` để tránh trùng lặp mã nguồn và tránh tra khóa lạ.
    private static let knownSeedKeys: Set<String> = Set(all.map(\.seedKey))

    /// Trả về `LocalizedStringResource` gắn `Bundle.module` của `Core/Data` cho một `seedKey` mặc định.
    public static func displayNameResource(
        for seedKey: String,
        locale: Locale = .current
    ) -> LocalizedStringResource? {
        guard knownSeedKeys.contains(seedKey) else { return nil }
        return LocalizedStringResource(
            String.LocalizationValue(stringLiteral: "category.\(seedKey)"),
            locale: locale,
            bundle: .atURL(Bundle.module.bundleURL)
        )
    }

    /// Trả về chuỗi tên hiển thị đã dịch theo `locale` cho một `seedKey` mặc định.
    public static func displayName(for seedKey: String, locale: Locale = .current) -> String? {
        guard let resource = displayNameResource(for: seedKey, locale: locale) else { return nil }
        return String(localized: resource)
    }
}

extension Model.Category {
    /// Tên hiển thị của danh mục: ưu tiên tên người dùng tự đặt/đổi; nếu rỗng thì tra theo `seedKey` trong catalog.
    public func displayName(locale: Locale = .current) -> String {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedName.isEmpty {
            return trimmedName
        }
        if let seedKey, let localized = DefaultCategories.displayName(for: seedKey, locale: locale) {
            return localized
        }
        return seedKey ?? name
    }
}
