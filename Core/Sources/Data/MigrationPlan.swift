//
//  MigrationPlan.swift
//  Core
//
//  Created by Le Hung on 16/12/26.
//

import Foundation
import SwiftData

public enum ChiTieuMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
    public static var stages: [MigrationStage] { [] }
}
