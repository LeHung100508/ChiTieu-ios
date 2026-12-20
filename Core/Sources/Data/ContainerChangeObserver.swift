//
//  ContainerChangeObserver.swift
//  Core
//
//  Created by Le Hung on 19/12/26.
//

import Foundation
import SwiftData
import os

private let observerLogger = Logger(subsystem: AppIdentifiers.bundleIdentifier, category: "ChangeObserver")

/// Bọc token observer của `NotificationCenter` để chuyển an toàn vào closure `onTermination`.
///
/// `@unchecked Sendable` an toàn vì `token` là hằng `let` bất biến và tài liệu Apple khẳng định
/// `NotificationCenter` là thread-safe khi gọi `removeObserver(_:)`:
/// https://developer.apple.com/documentation/foundation/notificationcenter
private final class NotificationTokenBox: @unchecked Sendable {
    let token: any NSObjectProtocol

    init(token: any NSObjectProtocol) {
        self.token = token
    }
}

/// Tạo `AsyncStream` phát snapshot ban đầu và tự phát lại mỗi khi bất kỳ `ModelContext` nào
/// thuộc cùng `ModelContainer` hoàn tất `save()` (`ModelContext.didSave`).
func observeContainerChanges<Value: Sendable>(
    container: ModelContainer,
    fetch: @escaping @Sendable () async throws -> Value
) -> AsyncStream<Value> {
    AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
        let (triggerStream, triggerContinuation) = AsyncStream<Void>.makeStream(
            bufferingPolicy: .bufferingNewest(1)
        )

        // Đăng ký đồng bộ trước khi trả stream để không bỏ lỡ lệnh save() gọi ngay sau observe*().
        let token = NotificationCenter.default.addObserver(
            forName: ModelContext.didSave,
            object: nil,
            queue: nil
        ) { [weak container] notification in
            guard let container,
                let savedContext = notification.object as? ModelContext,
                savedContext.container === container
            else { return }
            triggerContinuation.yield(())
        }
        let tokenBox = NotificationTokenBox(token: token)

        // Một task tiêu thụ tuần tự giúp các lần fetch không chồng chéo và không phát ngược thứ tự.
        let consumerTask = Task {
            for await _ in triggerStream {
                guard !Task.isCancelled else { break }
                do {
                    let snapshot = try await fetch()
                    continuation.yield(snapshot)
                } catch {
                    observerLogger.error(
                        "Lỗi nạp snapshot khi ModelContext lưu: \(error.localizedDescription, privacy: .public)"
                    )
                }
            }
        }

        // Kích hoạt phát snapshot khởi đầu.
        triggerContinuation.yield(())

        continuation.onTermination = { _ in
            NotificationCenter.default.removeObserver(tokenBox.token)
            triggerContinuation.finish()
            consumerTask.cancel()
        }
    }
}
