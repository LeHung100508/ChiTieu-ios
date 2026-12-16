//
//  PersistenceContainer.swift
//  Core
//
//  Created by Le Hung on 12/12/26.
//

import Foundation
import SwiftData

public enum PersistenceContainer {
    /// Container lưu dữ liệu thật trong App Group dùng chung giữa app chính và extension.
    public static func makeSharedContainer(
        groupIdentifier: String = AppIdentifiers.appGroupIdentifier
    ) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV1.self)
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            groupContainer: .identifier(groupIdentifier),
            cloudKitDatabase: .none
        )
        return try makeContainer(schema: schema, configuration: configuration)
    }

    /// Container nằm trong RAM cho unit test nhanh, tự giải phóng khi kết thúc test.
    public static func makeInMemoryContainer() throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV1.self)
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            groupContainer: .none,
            cloudKitDatabase: .none
        )
        return try makeContainer(schema: schema, configuration: configuration)
    }

    /// Container lưu ra một file cụ thể trên đĩa (dùng trong test mở lại store ở thư mục tạm).
    public static func makeContainer(at url: URL) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV1.self)
        let configuration = ModelConfiguration(
            schema: schema,
            url: url,
            cloudKitDatabase: .none
        )
        return try makeContainer(schema: schema, configuration: configuration)
    }

    // Mọi đường khởi tạo đều đi qua đây để luôn truyền cùng SchemaV1 và ChiTieuMigrationPlan.
    private static func makeContainer(
        schema: Schema,
        configuration: ModelConfiguration
    ) throws -> ModelContainer {
        try ModelContainer(
            for: schema,
            migrationPlan: ChiTieuMigrationPlan.self,
            configurations: [configuration]
        )
    }
}
