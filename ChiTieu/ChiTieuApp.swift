//
//  ChiTieuApp.swift
//  ChiTieu
//
//  Created by Le Hung on 14/11/26.
//

import Data
import Model
import Parser
import SwiftData
import SwiftUI
import os

private let logger = Logger(subsystem: AppIdentifiers.bundleIdentifier, category: "App")

@main
struct ChiTieuApp: App {
    private let parserConfiguration: ParserConfiguration?
    private let modelContainer: ModelContainer
    private let repositories: AppRepositories

    init() {
        self.parserConfiguration = Self.loadParserConfiguration()
        do {
            let container = try PersistenceContainer.makeSharedContainer()
            self.modelContainer = container
            Self.seedDefaultCategoriesIfNeeded(in: container)
            self.repositories = AppRepositories(modelContainer: container)
        } catch {
            logger.fault("Không thể khởi tạo ModelContainer: \(error.localizedDescription, privacy: .public)")
            fatalError("Không thể khởi tạo ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView(parserConfiguration: parserConfiguration)
                .environment(\.repositories, repositories)
        }
    }

    private static func seedDefaultCategoriesIfNeeded(in container: ModelContainer) {
        let context = ModelContext(container)
        let flag = UserDefaultsCategorySeedFlag()
        do {
            try CategorySeeder.seedIfNeeded(in: context, flag: flag)
        } catch {
            logger.error("Không thể nạp danh mục mặc định: \(error.localizedDescription, privacy: .public)")
        }
    }

    private static func loadParserConfiguration() -> ParserConfiguration? {
        guard let url = Bundle.main.url(forResource: "category_keywords", withExtension: "json") else {
            logger.error("Không tìm thấy file category_keywords.json trong Bundle.main")
            return nil
        }
        do {
            let data = try Foundation.Data(contentsOf: url)
            let dictionary = try CategoryDictionary(data: data)
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh") ?? .current
            let defaultWallets = [
                WalletAlias(key: "cash", aliases: ["tiền mặt", "ví tiền mặt", "tien mat"])
            ]
            return ParserConfiguration(dictionary: dictionary, wallets: defaultWallets, calendar: calendar)
        } catch {
            logger.error("Lỗi nạp hoặc giải mã category_keywords.json: \(error.localizedDescription)")
            return nil
        }
    }
}
