//
//  CategoryRepositoryActor.swift
//  Core
//
//  Created by Le Hung on 19/12/26.
//

import Foundation
import Model
import SwiftData

/// Cài đặt `CategoryRepository` bằng `@ModelActor`, thực thi luật chặn xóa danh mục còn giao dịch/con.
@ModelActor
public actor SwiftDataCategoryRepository: CategoryRepository {
    public func fetchCategoryTree(type: CategoryType?, includeHidden: Bool) throws -> [CategoryNode] {
        try DataQueries.fetchCategoryTree(type: type, includeHidden: includeHidden, in: modelContext)
    }

    public func observeCategoryTree(type: CategoryType?, includeHidden: Bool) -> AsyncStream<[CategoryNode]> {
        observeContainerChanges(container: modelContainer) {
            try await self.fetchCategoryTree(type: type, includeHidden: includeHidden)
        }
    }

    @discardableResult
    public func upsertCategory(_ category: Model.Category) throws -> UUID {
        let parentEntity = try resolveParent(for: category)

        let categoryId = category.id
        let descriptor = FetchDescriptor<CategoryEntity>(predicate: #Predicate { $0.id == categoryId })
        if let existing = try modelContext.fetch(descriptor).first {
            // Khóa đổi loại Chi/Thu cho mọi danh mục đã tồn tại (khớp `isTypeLocked` của Android S1-10).
            if let existingType = CategoryType(rawValue: existing.typeRawValue) {
                try RepositoryRules.validateCategoryTypeImmutable(
                    existingType: existingType,
                    updatedType: category.type,
                    categoryId: category.id
                )
            } else if existing.typeRawValue != category.type.rawValue {
                throw RepositoryError.cannotChangeCategoryType(categoryId: category.id)
            }

            existing.name = category.name
            existing.typeRawValue = category.type.rawValue
            existing.icon = category.icon
            existing.color = category.color
            existing.isHidden = category.isHidden
            existing.sortOrder = category.sortOrder
            existing.seedKey = category.seedKey
            existing.parent = parentEntity
        } else {
            modelContext.insert(CategoryEntity(from: category, parent: parentEntity))
        }

        try modelContext.save()
        return category.id
    }

    public func setHidden(_ isHidden: Bool, categoryId: UUID) throws {
        let descriptor = FetchDescriptor<CategoryEntity>(predicate: #Predicate { $0.id == categoryId })
        guard let existing = try modelContext.fetch(descriptor).first else {
            throw RepositoryError.categoryNotFound(categoryId)
        }
        existing.isHidden = isHidden
        try modelContext.save()
    }

    public func deleteCategory(id: UUID) throws {
        let descriptor = FetchDescriptor<CategoryEntity>(predicate: #Predicate { $0.id == id })
        guard let existing = try modelContext.fetch(descriptor).first else {
            throw RepositoryError.categoryNotFound(id)
        }

        // Chặn xóa khi còn danh mục con hoặc bất kỳ giao dịch nào (tính cả giao dịch đã xóa mềm).
        try RepositoryRules.validateCategoryDeletion(
            categoryId: id,
            hasChildren: !(existing.children ?? []).isEmpty,
            hasTransactions: !(existing.transactions ?? []).isEmpty
        )

        modelContext.delete(existing)
        try modelContext.save()
    }

    private func resolveParent(for category: Model.Category) throws -> CategoryEntity? {
        guard let parentId = category.parentId else { return nil }
        let descriptor = FetchDescriptor<CategoryEntity>(predicate: #Predicate { $0.id == parentId })
        let parentEntity = try modelContext.fetch(descriptor).first
        let parentDomain = try parentEntity?.toDomain()
        try RepositoryRules.validateCategoryParent(for: category, parent: parentDomain)
        return parentEntity
    }
}
