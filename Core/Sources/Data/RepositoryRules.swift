//
//  RepositoryRules.swift
//  Core
//
//  Created by Le Hung on 19/12/26.
//

import Foundation
import Model

/// Tập các hàm thuần kiểm tra luật nghiệp vụ dùng chung cho cả `@ModelActor` thật lẫn Fake trong `CoreTesting`.
public enum RepositoryRules {
    /// Chặn bí danh trùng trong cùng một ví, trùng với bí danh ví khác, hoặc trùng tên ví khác
    /// (so sánh sau khi chuẩn hóa tiếng Việt giống `WalletMatcher`).
    public static func validateUniqueWalletAliases(
        for wallet: Wallet,
        existingWallets: [Wallet]
    ) throws {
        var seenInWallet: Set<String> = []
        var candidateAliases: [(raw: String, normalized: String)] = []

        for alias in wallet.aliases {
            let normalized = VietnameseTextNormalizer.normalizeKey(alias)
            guard !normalized.isEmpty else { continue }
            if !seenInWallet.insert(normalized).inserted {
                throw RepositoryError.duplicateWalletAlias(alias: alias)
            }
            candidateAliases.append((raw: alias, normalized: normalized))
        }

        let otherKeys = normalizedKeysOfOtherWallets(existingWallets, excluding: wallet.id)
        let normalizedName = VietnameseTextNormalizer.normalizeKey(wallet.name)
        if otherKeys.contains(normalizedName) {
            throw RepositoryError.duplicateWalletAlias(alias: wallet.name)
        }
        for candidate in candidateAliases where otherKeys.contains(candidate.normalized) {
            throw RepositoryError.duplicateWalletAlias(alias: candidate.raw)
        }
    }

    /// Kiểm tra danh mục cha hợp lệ: chỉ cho phép con 1 cấp và phải cùng loại Chi/Thu với cha.
    public static func validateCategoryParent(
        for category: Model.Category,
        parent: Model.Category?
    ) throws {
        guard let parentId = category.parentId else { return }
        guard let parent else {
            throw RepositoryError.categoryNotFound(parentId)
        }
        guard parent.parentId == nil, parent.type == category.type else {
            throw RepositoryError.invalidCategoryParent(categoryId: parentId)
        }
    }

    /// Khóa đổi loại Chi/Thu với mọi danh mục đã tồn tại (khớp `isTypeLocked` của Android S1-10),
    /// kể cả khi chưa có giao dịch hay danh mục con.
    public static func validateCategoryTypeImmutable(
        existingType: CategoryType,
        updatedType: CategoryType,
        categoryId: UUID
    ) throws {
        if existingType != updatedType {
            throw RepositoryError.cannotChangeCategoryType(categoryId: categoryId)
        }
    }

    /// Chặn xóa danh mục nếu còn danh mục con hoặc bất kỳ giao dịch nào (tính cả giao dịch đã xóa mềm).
    public static func validateCategoryDeletion(
        categoryId: UUID,
        hasChildren: Bool,
        hasTransactions: Bool
    ) throws {
        if hasChildren {
            throw RepositoryError.categoryHasChildren(categoryId: categoryId)
        }
        if hasTransactions {
            throw RepositoryError.categoryHasTransactions(categoryId: categoryId)
        }
    }

    private static func normalizedKeysOfOtherWallets(
        _ wallets: [Wallet],
        excluding walletId: UUID
    ) -> Set<String> {
        var keys: Set<String> = []
        for other in wallets where other.id != walletId {
            let normalizedName = VietnameseTextNormalizer.normalizeKey(other.name)
            if !normalizedName.isEmpty {
                keys.insert(normalizedName)
            }
            for alias in other.aliases {
                let normalizedAlias = VietnameseTextNormalizer.normalizeKey(alias)
                if !normalizedAlias.isEmpty {
                    keys.insert(normalizedAlias)
                }
            }
        }
        return keys
    }
}
