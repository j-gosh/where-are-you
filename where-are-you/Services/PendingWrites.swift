//
//  PendingWrites.swift
//  where-are-you
//

import Foundation
import Observation
import OSLog

/// Settings changes saved on this device that the server hasn't confirmed yet.
///
/// Offline, Firestore queues a write and only finishes it once the server confirms. Services
/// show the change straight away, wait a little, then leave the write to finish here, so a
/// toggle never hangs and the UI can say the change will sync later.
@MainActor
@Observable
final class PendingWrites {
    /// Writes that outlasted the timeout and are still waiting.
    private(set) var count = 0

    var isWaiting: Bool { count > 0 }

    @ObservationIgnored private let timeout: Duration
    @ObservationIgnored private let logger: Logger

    init(timeout: Duration, logger: Logger) {
        self.timeout = timeout
        self.logger = logger
    }

    /// Throws if the write fails within the timeout. Returns once it succeeds, or once it's
    /// still pending after the timeout.
    func perform(_ write: @escaping @Sendable () async throws -> Void) async throws {
        let task = Task { try await write() }
        do {
            try await withTimeout(timeout) { try await task.value }
        } catch is TimeoutError {
            count += 1
            Task { [logger] in
                do {
                    try await task.value
                } catch {
                    // The listeners bring back what the server has.
                    logger.error("A queued change failed: \(error.localizedDescription, privacy: .public)")
                }
                count -= 1
            }
        }
    }
}
