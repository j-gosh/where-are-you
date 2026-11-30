//
//  Listening.swift
//  where-are-you
//

import Foundation
import OSLog

/// Follows a backend listener until the calling task is cancelled.
///
/// Firestore ends a listener for good on an error (lost permission, a network failure it gave
/// up on). This subscribes again after `retryDelay`, doubling the delay after each failure up
/// to `maxRetryDelay`, and starts over once values arrive again.
@MainActor
func keepListening<Element>(
    _ name: String,
    logger: Logger,
    retryDelay: Duration = .seconds(1),
    maxRetryDelay: Duration = .seconds(60),
    to subscribe: () -> AsyncThrowingStream<Element, Error>,
    onValue: (Element) async -> Void
) async {
    var delay = retryDelay
    while !Task.isCancelled {
        do {
            for try await value in subscribe() {
                delay = retryDelay
                await onValue(value)
            }
            // Ended without an error: only happens when cancelled.
            return
        } catch {
            logger.error("\(name, privacy: .public) listener failed, retrying in \(String(describing: delay), privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
        do {
            try await Task.sleep(for: delay)
        } catch {
            return
        }
        delay = min(delay * 2, maxRetryDelay)
    }
}
