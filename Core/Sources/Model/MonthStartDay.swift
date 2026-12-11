//
//  MonthStartDay.swift
//  Core
//
//  Created by Le Hung on 9/12/26.
//

public struct MonthStartDay: Sendable, Hashable, Codable {
    public let value: Int
    public static let defaultDay = MonthStartDay(unchecked: 1)

    private init(unchecked value: Int) {
        self.value = value
    }

    public init(_ value: Int) throws(DomainModelError) {
        guard (1...28).contains(value) else {
            throw .invalidMonthStartDay
        }
        self.value = value
    }
}

extension MonthStartDay {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(Int.self)
        try self.init(raw)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}
