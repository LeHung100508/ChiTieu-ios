//
//  MigrationPlan.swift
//  Core
//
//  Created by Le Hung on 16/12/26.
//

import Foundation
import SwiftData

enum ChiTieuMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
