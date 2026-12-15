//
//  DataQueries.swift
//  Core
//
//  Created by Le Hung on 14/12/26.
//

import Foundation
import Model
import SwiftData
import os

private let logger = Logger(subsystem: AppIdentifiers.bundleIdentifier, category: "DataQueries")
private typealias DomainCategory = Model.Category

/// Tập các truy vấn đọc SwiftData trả về struct domain (không đưa `@Model` ra ngoài `Core/Data`).
public enum DataQueries {
    /// Lấy danh sách ví kèm số dư, sắp xếp ổn định theo thứ tự tạo (`createdAt`).
    public static func fetchWalletsWithBalance(
        includeArchived: Bool = false,
        in context: ModelContext
    ) throws -> [WalletWithBalance] {
        // Khi includeArchived == false, lọc ngay trong #Predicate để chỉ lấy ví đang hoạt động.
        let predicate: Predicate<WalletEntity>? =
            includeArchived ? nil : #Predicate<WalletEntity> { !$0.isArchived }

        let walletDescriptor = FetchDescriptor<WalletEntity>(
            predicate: predicate,
            sortBy: [
                SortDescriptor(\WalletEntity.createdAt, order: .forward),
                SortDescriptor(\WalletEntity.name, order: .forward),
            ]
        )

        let walletEntities = try context.fetch(walletDescriptor)
        let balanceDeltas = try calculateBalanceDeltas(in: context)

        // Bỏ qua bản ghi lỗi (nếu có) thay vì làm sập cả danh sách; log chỉ gồm id và loại lỗi.
        return walletEntities.compactMap { entity -> WalletWithBalance? in
            do {
                let wallet = try entity.toDomain()
                let totalAmount = wallet.initialBalance.amount + (balanceDeltas[wallet.id] ?? 0)
                return WalletWithBalance(wallet: wallet, balance: Money(totalAmount))
            } catch {
                logMappingError(entityName: "WalletEntity", id: entity.id, error: error)
                return nil
            }
        }
    }

    /// Tính biến động số dư của từng ví từ mọi giao dịch chưa bị xóa mềm.
    private static func calculateBalanceDeltas(in context: ModelContext) throws -> [UUID: Int64] {
        // Bắt buộc lọc xóa mềm ngay trong #Predicate (ghi chú 3 của lead).
        let transactionDescriptor = FetchDescriptor<TransactionEntity>(
            predicate: #Predicate<TransactionEntity> { $0.deletedAt == nil }
        )
        let transactionEntities = try context.fetch(transactionDescriptor)

        var deltas: [UUID: Int64] = [:]
        for entity in transactionEntities {
            let transaction: Transaction
            do {
                transaction = try entity.toDomain()
            } catch {
                // Không ghi nội dung giao dịch hay số tiền vào log (bảo vệ quyền riêng tư).
                logMappingError(entityName: "TransactionEntity", id: entity.id, error: error)
                continue
            }

            switch transaction.type {
            case .income:
                deltas[transaction.walletId, default: 0] += transaction.amount.amount
            case .expense:
                deltas[transaction.walletId, default: 0] -= transaction.amount.amount
            case .transfer:
                // Chuyển khoản ảnh hưởng 2 ví: trừ ở ví nguồn và cộng ở ví đích.
                deltas[transaction.walletId, default: 0] -= transaction.amount.amount
                if let toWalletId = transaction.toWalletId {
                    deltas[toWalletId, default: 0] += transaction.amount.amount
                }
            }
        }
        return deltas
    }

    /// Lấy cây danh mục 2 cấp (gốc + danh sách con), giữ thứ tự theo `sortOrder` rồi `name`.
    public static func fetchCategoryTree(
        type: CategoryType? = nil,
        includeHidden: Bool = false,
        in context: ModelContext
    ) throws -> [CategoryNode] {
        // Trích rawValue ra biến cục bộ trước khi đưa vào #Predicate.
        let predicate: Predicate<CategoryEntity>?
        if let type {
            let typeRaw = type.rawValue
            predicate =
                includeHidden
                ? #Predicate<CategoryEntity> { $0.typeRawValue == typeRaw }
                : #Predicate<CategoryEntity> { $0.typeRawValue == typeRaw && !$0.isHidden }
        } else {
            predicate = includeHidden ? nil : #Predicate<CategoryEntity> { !$0.isHidden }
        }

        let descriptor = FetchDescriptor<CategoryEntity>(
            predicate: predicate,
            sortBy: [
                SortDescriptor(\CategoryEntity.sortOrder, order: .forward),
                SortDescriptor(\CategoryEntity.name, order: .forward),
            ]
        )

        let entities = try context.fetch(descriptor)
        let categories: [DomainCategory] = entities.compactMap { entity in
            do {
                return try entity.toDomain()
            } catch {
                logMappingError(entityName: "CategoryEntity", id: entity.id, error: error)
                return nil
            }
        }

        // Mảng `categories` đã sắp xếp sẵn nên cả danh mục gốc lẫn danh mục con đều giữ đúng thứ tự.
        var roots: [DomainCategory] = []
        var childrenByParent: [UUID: [DomainCategory]] = [:]
        for category in categories {
            if let parentId = category.parentId {
                childrenByParent[parentId, default: []].append(category)
            } else {
                roots.append(category)
            }
        }

        return roots.map { root in
            CategoryNode(category: root, children: childrenByParent[root.id] ?? [])
        }
    }

    /// Lấy danh sách giao dịch chưa xóa mềm trong khoảng thời gian nửa mở `[startDate, endDate)`.
    public static func fetchTransactions(
        from startDate: Date,
        to endDate: Date,
        in context: ModelContext
    ) throws -> [Transaction] {
        // Bắt buộc lọc xóa mềm và dùng nửa mở `>= startDate && < endDate` (khớp S1-03 Android).
        let predicate = #Predicate<TransactionEntity> { transaction in
            transaction.deletedAt == nil
                && transaction.occurredAt >= startDate
                && transaction.occurredAt < endDate
        }

        let descriptor = FetchDescriptor<TransactionEntity>(
            predicate: predicate,
            sortBy: [
                SortDescriptor(\TransactionEntity.occurredAt, order: .reverse),
                SortDescriptor(\TransactionEntity.createdAt, order: .reverse),
            ]
        )

        let entities = try context.fetch(descriptor)
        return entities.compactMap { entity in
            do {
                return try entity.toDomain()
            } catch {
                logMappingError(entityName: "TransactionEntity", id: entity.id, error: error)
                return nil
            }
        }
    }
    /// Tính tổng tiền theo danh mục trong khoảng nửa mở `[startDate, endDate)`,
    /// cộng dồn tổng của danh mục con lên danh mục cha (khớp quy tắc S1-03 Android).
    public static func fetchCategoryTotals(
        type: TransactionType = .expense,
        from startDate: Date,
        to endDate: Date,
        in context: ModelContext
    ) throws -> [CategoryTotal] {
        // Trích rawValue ra biến cục bộ trước khi đưa vào #Predicate.
        let typeRaw = type.rawValue
        let transactionDescriptor = FetchDescriptor<TransactionEntity>(
            predicate: #Predicate<TransactionEntity> { transaction in
                transaction.deletedAt == nil
                    && transaction.typeRawValue == typeRaw
                    && transaction.occurredAt >= startDate
                    && transaction.occurredAt < endDate
            }
        )

        var directTotals: [UUID: Int64] = [:]
        for entity in try context.fetch(transactionDescriptor) {
            let transaction: Transaction
            do {
                transaction = try entity.toDomain()
            } catch {
                logMappingError(entityName: "TransactionEntity", id: entity.id, error: error)
                continue
            }
            guard let categoryId = transaction.categoryId else { continue }
            directTotals[categoryId, default: 0] += transaction.amount.amount
        }

        // Map danh mục con -> id danh mục cha để cộng dồn lên cha.
        let parentByCategoryId = try fetchParentCategoryMap(in: context)
        var rolledUpTotals = directTotals
        for (categoryId, directAmount) in directTotals {
            if let parentId = parentByCategoryId[categoryId] {
                rolledUpTotals[parentId, default: 0] += directAmount
            }
        }

        return
            rolledUpTotals
            .map { categoryId, totalAmount in
                CategoryTotal(
                    categoryId: categoryId,
                    directTotal: Money(directTotals[categoryId] ?? 0),
                    total: Money(totalAmount)
                )
            }
            .sorted { lhs, rhs in
                if lhs.total != rhs.total { return lhs.total > rhs.total }
                return lhs.categoryId.uuidString < rhs.categoryId.uuidString
            }
    }

    /// Trả về ánh xạ `[childCategoryId: parentCategoryId]` cho mọi danh mục có cha hợp lệ.
    private static func fetchParentCategoryMap(in context: ModelContext) throws -> [UUID: UUID] {
        let entities = try context.fetch(FetchDescriptor<CategoryEntity>())
        var map: [UUID: UUID] = [:]
        for entity in entities {
            // Chặn tự cộng đúp nếu dữ liệu DB có lỗi danh mục tự trỏ vào chính mình.
            if let parentId = entity.parent?.id, parentId != entity.id {
                map[entity.id] = parentId
            }
        }
        return map
    }

    /// Ghi log bản ghi lỗi khi chuyển đổi sang domain; chỉ ghi tên entity, id và loại lỗi (không ghi nội dung giao dịch).
    private static func logMappingError(entityName: String, id: UUID, error: any Error) {
        let errorType = String(describing: type(of: error))
        logger.error(
            "Bỏ qua \(entityName, privacy: .public) lỗi id=\(id.uuidString, privacy: .public): \(errorType, privacy: .public)"
        )
    }
}
