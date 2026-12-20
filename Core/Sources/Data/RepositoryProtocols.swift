//
//  RepositoryProtocols.swift
//  Core
//
//  Created by Le Hung on 19/12/26.
//

import Foundation
import Model

/// Các lỗi nghiệp vụ có kiểu rõ ràng do tầng Repository ném ra (thay cho ràng buộc unique/.deny bị CloudKit cấm).
public enum RepositoryError: Error, Equatable, Sendable {
    case walletNotFound(UUID)
    case categoryNotFound(UUID)
    case transactionNotFound(UUID)
    /// Bí danh trùng trong cùng một ví, trùng với bí danh ví khác, hoặc trùng tên ví khác (sau khi chuẩn hóa).
    case duplicateWalletAlias(alias: String)
    /// Chặn xóa danh mục vẫn còn giao dịch gắn vào (tính cả giao dịch đã xóa mềm để Hoàn tác không mất danh mục).
    case categoryHasTransactions(categoryId: UUID)
    /// Chặn xóa danh mục vẫn còn danh mục con trực thuộc.
    case categoryHasChildren(categoryId: UUID)
    /// Danh mục cha không hợp lệ (ví dụ khác loại Chi/Thu hoặc chọn danh mục đã là con làm cha).
    case invalidCategoryParent(categoryId: UUID)
    /// Không được đổi loại Chi/Thu với mọi danh mục đã tồn tại (khớp `isTypeLocked` của Android S1-10).
    case cannotChangeCategoryType(categoryId: UUID)
}

/// Giao diện truy cập dữ liệu Ví (chỉ nhận/trả struct domain, không lộ `@Model`).
public protocol WalletRepository: Sendable {
    func fetchWallets(includeArchived: Bool) async throws -> [WalletWithBalance]
    func observeWallets(includeArchived: Bool) async -> AsyncStream<[WalletWithBalance]>
    /// Thêm mới hoặc cập nhật ví tại chỗ (giữ nguyên `createdAt`), trả về `id` của ví.
    @discardableResult
    func upsertWallet(_ wallet: Wallet) async throws -> UUID
    func setArchived(_ isArchived: Bool, walletId: UUID) async throws
}

extension WalletRepository {
    public func fetchWallets(includeArchived: Bool = false) async throws -> [WalletWithBalance] {
        try await fetchWallets(includeArchived: includeArchived)
    }

    public func observeWallets(includeArchived: Bool = false) async -> AsyncStream<[WalletWithBalance]> {
        await observeWallets(includeArchived: includeArchived)
    }
}

/// Giao diện truy cập dữ liệu Danh mục.
public protocol CategoryRepository: Sendable {
    func fetchCategoryTree(type: CategoryType?, includeHidden: Bool) async throws -> [CategoryNode]
    func observeCategoryTree(type: CategoryType?, includeHidden: Bool) async -> AsyncStream<[CategoryNode]>
    @discardableResult
    func upsertCategory(_ category: Model.Category) async throws -> UUID
    func setHidden(_ isHidden: Bool, categoryId: UUID) async throws
    func deleteCategory(id: UUID) async throws
}

extension CategoryRepository {
    public func fetchCategoryTree(
        type: CategoryType? = nil,
        includeHidden: Bool = false
    ) async throws -> [CategoryNode] {
        try await fetchCategoryTree(type: type, includeHidden: includeHidden)
    }

    public func observeCategoryTree(
        type: CategoryType? = nil,
        includeHidden: Bool = false
    ) async -> AsyncStream<[CategoryNode]> {
        await observeCategoryTree(type: type, includeHidden: includeHidden)
    }
}

/// Giao diện truy cập dữ liệu Giao dịch và tổng hợp theo danh mục.
public protocol TransactionRepository: Sendable {
    func fetchTransactions(from startDate: Date, to endDate: Date) async throws -> [Transaction]
    func observeTransactions(from startDate: Date, to endDate: Date) async -> AsyncStream<[Transaction]>
    func fetchCategoryTotals(
        type: TransactionType,
        from startDate: Date,
        to endDate: Date
    ) async throws -> [CategoryTotal]
    func observeCategoryTotals(
        type: TransactionType,
        from startDate: Date,
        to endDate: Date
    ) async -> AsyncStream<[CategoryTotal]>
    @discardableResult
    func upsertTransaction(_ transaction: Transaction) async throws -> UUID
    func softDeleteTransaction(id: UUID, at deletedAt: Date) async throws
    func restoreTransaction(id: UUID) async throws
}

extension TransactionRepository {
    public func fetchCategoryTotals(
        type: TransactionType = .expense,
        from startDate: Date,
        to endDate: Date
    ) async throws -> [CategoryTotal] {
        try await fetchCategoryTotals(type: type, from: startDate, to: endDate)
    }

    public func observeCategoryTotals(
        type: TransactionType = .expense,
        from startDate: Date,
        to endDate: Date
    ) async -> AsyncStream<[CategoryTotal]> {
        await observeCategoryTotals(type: type, from: startDate, to: endDate)
    }

    public func softDeleteTransaction(id: UUID, at deletedAt: Date = Date()) async throws {
        try await softDeleteTransaction(id: id, at: deletedAt)
    }
}
