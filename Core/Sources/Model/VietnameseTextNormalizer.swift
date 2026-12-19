//
//  VietnameseTextNormalizer.swift
//  Core
//
//  Created by Le Hung on 19/12/26.
//

import Foundation

/// Tiện ích chuẩn hóa chuỗi tiếng Việt thuần Foundation, dùng chung cho cả `Parser` và `Data`.
public enum VietnameseTextNormalizer {
    private static let vietnameseLocale = Locale(identifier: "vi_VN")

    /// Bỏ dấu tiếng Việt và đưa về chữ thường, bảo đảm xử lý đúng chữ 'đ' và 'Đ'.
    public static func stripDiacritics(_ text: String) -> String {
        let lower = text.lowercased(with: vietnameseLocale)
        let replacedD = lower.replacingOccurrences(of: "đ", with: "d")
        return replacedD.folding(options: .diacriticInsensitive, locale: vietnameseLocale)
    }

    /// Thu gọn các khoảng trắng và tab liên tiếp thành một dấu cách đơn, cắt khoảng trắng 2 đầu.
    public static func normalizeWhitespace(_ text: String) -> String {
        let whitespacePattern = #/\s+/#
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacing(whitespacePattern, with: " ")
    }

    /// Khóa chuẩn hóa để so khớp không phân biệt hoa thường, dấu tiếng Việt và khoảng trắng thừa
    /// (khớp quy tắc nhận diện bí danh ví của `WalletMatcher`).
    public static func normalizeKey(_ text: String) -> String {
        stripDiacritics(normalizeWhitespace(text))
    }
}
