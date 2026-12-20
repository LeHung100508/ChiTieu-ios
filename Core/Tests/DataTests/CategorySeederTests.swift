//
//  CategorySeederTests.swift
//  Core
//
//  Created by Le Hung on 17/12/26.
//

import Foundation
import Model
import SwiftData
import Testing

@testable import Data

private typealias DomainCategory = Model.Category

@Suite("CategorySeeder")
struct CategorySeederTests {
    private final class InMemorySeedFlag: CategorySeedFlag, @unchecked Sendable {
        var hasSeededDefaultCategories: Bool = false

        func markDefaultCategoriesSeeded() {
            hasSeededDefaultCategories = true
        }
    }

    private struct KeywordDictionaryFile: Decodable {
        let categories: [String: [String]]
    }

    private let container: ModelContainer
    private let context: ModelContext

    init() throws {
        container = try PersistenceContainer.makeInMemoryContainer()
        context = ModelContext(container)
    }

    @Test func seededKeysMatchParserDictionaryPlusExpenseFallback() throws {
        let flag = InMemorySeedFlag()
        let didSeed = try CategorySeeder.seedIfNeeded(in: context, flag: flag)

        #expect(didSeed)
        #expect(flag.hasSeededDefaultCategories)

        let entities = try context.fetch(FetchDescriptor<CategoryEntity>())
        let domains = try entities.map { try $0.toDomain() }

        #expect(domains.count == 18)
        #expect(domains.filter { $0.type == .expense }.count == 13)
        #expect(domains.filter { $0.type == .income }.count == 5)
        // MVP không có danh mục con mặc định và để `name` rỗng để lấy tên theo ngôn ngữ.
        #expect(domains.allSatisfy { $0.parentId == nil && $0.name.isEmpty })

        let seededKeys = domains.compactMap(\.seedKey)
        #expect(seededKeys.count == 18)
        #expect(Set(seededKeys).count == 18)

        var expectedKeys = try loadParserDictionarySeedKeys()
        expectedKeys.insert("other_expense")
        #expect(Set(seededKeys) == expectedKeys)
    }

    @Test func seedingTwiceDoesNotDuplicateCategories() throws {
        let flag = InMemorySeedFlag()

        let firstRun = try CategorySeeder.seedIfNeeded(in: context, flag: flag)
        let secondRun = try CategorySeeder.seedIfNeeded(in: context, flag: flag)

        #expect(firstRun)
        #expect(!secondRun)

        let entities = try context.fetch(FetchDescriptor<CategoryEntity>())
        #expect(entities.count == 18)
    }

    @Test func deletingSeededCategoryAndReseedingDoesNotRecreateIt() throws {
        let flag = InMemorySeedFlag()
        try CategorySeeder.seedIfNeeded(in: context, flag: flag)

        let targetKey = "pets"
        let descriptor = FetchDescriptor<CategoryEntity>(
            predicate: #Predicate<CategoryEntity> { $0.seedKey == targetKey }
        )
        let petsEntity = try #require(try context.fetch(descriptor).first)
        context.delete(petsEntity)
        try context.save()

        #expect(try context.fetch(FetchDescriptor<CategoryEntity>()).count == 17)

        // Gọi lại seeder (mô phỏng mở app lần hai): không được tạo lại danh mục "pets" đã xóa.
        let secondRun = try CategorySeeder.seedIfNeeded(in: context, flag: flag)
        #expect(!secondRun)

        let remaining = try context.fetch(FetchDescriptor<CategoryEntity>())
        #expect(remaining.count == 17)
        #expect(try context.fetch(descriptor).isEmpty)
    }

    @Test func everySeedKeyHasLocalizedDisplayNameInVietnameseAndEnglish() throws {
        let viLocale = Locale(identifier: "vi_VN")
        let enLocale = Locale(identifier: "en_US")
        var viNames: [String] = []
        var enNames: [String] = []

        for seed in DefaultCategories.all {
            let viName = try #require(DefaultCategories.displayName(for: seed.seedKey, locale: viLocale))
            let enName = try #require(DefaultCategories.displayName(for: seed.seedKey, locale: enLocale))
            let rawKey = "category.\(seed.seedKey)"

            #expect(!viName.isEmpty)
            #expect(!enName.isEmpty)
            // Chứng minh bản dịch thật tồn tại trong catalog chứ không rơi về khóa thô.
            #expect(viName != rawKey)
            #expect(enName != rawKey)
            #expect(viName != enName)
            viNames.append(viName)
            enNames.append(enName)
        }

        // Không có hai seedKey nào trùng tên hiển thị trong cùng một ngôn ngữ.
        #expect(Set(viNames).count == DefaultCategories.all.count)
        #expect(Set(enNames).count == DefaultCategories.all.count)

        #expect(DefaultCategories.displayName(for: "food_dining", locale: viLocale) == "Ăn uống")
        #expect(DefaultCategories.displayName(for: "food_dining", locale: enLocale) == "Food & Dining")
        #expect(DefaultCategories.displayName(for: "other_expense", locale: viLocale) == "Khác")
        #expect(DefaultCategories.displayName(for: "other_expense", locale: enLocale) == "Other")
        #expect(DefaultCategories.displayName(for: "other_income", locale: viLocale) == "Thu khác")
        #expect(DefaultCategories.displayName(for: "other_income", locale: enLocale) == "Other Income")
        #expect(DefaultCategories.displayName(for: "groceries", locale: viLocale) == "Đi chợ")
        #expect(DefaultCategories.displayName(for: "bills", locale: enLocale) == "Bills & Utilities")
        #expect(DefaultCategories.displayName(for: "unknown_seed_key", locale: viLocale) == nil)
    }

    @Test func categoryDisplayNamePrefersCustomNameOverSeedKey() throws {
        let viLocale = Locale(identifier: "vi_VN")
        let enLocale = Locale(identifier: "en_US")

        let defaultCategory = try DomainCategory(
            name: "",
            type: .expense,
            icon: "fork.knife",
            color: "#1E7A4E",
            seedKey: "food_dining"
        )
        #expect(defaultCategory.displayName(locale: viLocale) == "Ăn uống")
        #expect(defaultCategory.displayName(locale: enLocale) == "Food & Dining")

        let renamedCategory = try DomainCategory(
            name: "Ăn vặt",
            type: .expense,
            icon: "fork.knife",
            color: "#1E7A4E",
            seedKey: "food_dining"
        )
        #expect(renamedCategory.displayName(locale: viLocale) == "Ăn vặt")
        #expect(renamedCategory.displayName(locale: enLocale) == "Ăn vặt")
    }

    private func loadParserDictionarySeedKeys(filePath: String = #filePath) throws -> Set<String> {
        let repoRoot = URL(fileURLWithPath: filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let url = repoRoot.appendingPathComponent("docs/shared/parser/category_keywords.json")
        let rawData = try Foundation.Data(contentsOf: url)
        let decoded = try JSONDecoder().decode(KeywordDictionaryFile.self, from: rawData)
        return Set(decoded.categories.keys)
    }
}
