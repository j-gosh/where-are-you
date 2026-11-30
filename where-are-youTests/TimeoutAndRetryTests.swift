//
//  TimeoutAndRetryTests.swift
//  where-are-youTests
//

import Foundation
import OSLog
import Testing
@testable import where_are_you

@MainActor
struct TimeoutAndRetryTests {
    private struct Failure: Error {}

    /// Collects what a listener delivered, and counts subscriptions.
    @MainActor
    private final class Log {
        var subscriptions = 0
        var values: [Int] = []
    }

    @Test func timeoutReturnsAResultThatArrivesInTime() async throws {
        let value = try await withTimeout(.seconds(5)) { 42 }
        #expect(value == 42)
    }

    @Test func timeoutStopsWaitingForWorkThatIgnoresCancellation() async {
        let started = ContinuousClock.now

        await #expect(throws: TimeoutError.self) {
            // Like an offline Firestore write: never finishes in time, ignores cancellation.
            try await withTimeout(.milliseconds(50)) {
                await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                    DispatchQueue.global().asyncAfter(deadline: .now() + 3) { continuation.resume() }
                }
            }
        }

        #expect(ContinuousClock.now - started < .seconds(2))
    }

    @Test func timeoutPassesOnTheOperationsError() async {
        await #expect(throws: Failure.self) {
            try await withTimeout(.seconds(5)) { () async throws -> Int in throw Failure() }
        }
    }

    @Test func listenerSubscribesAgainAfterAFailure() async {
        let log = Log()
        let task = Task {
            await keepListening("Test", logger: .sharing, retryDelay: .milliseconds(10), to: {
                log.subscriptions += 1
                let subscription = log.subscriptions
                return AsyncThrowingStream<Int, Error> { continuation in
                    continuation.yield(subscription)
                    if subscription == 1 {
                        continuation.finish(throwing: Failure())
                    }
                }
            }) { value in
                log.values.append(value)
            }
        }
        defer { task.cancel() }

        #expect(await eventually { log.values == [1, 2] })
        #expect(log.subscriptions == 2)
    }

    @Test func listenerStopsWhenCancelled() async {
        let log = Log()
        let task = Task {
            await keepListening("Test", logger: .sharing, retryDelay: .milliseconds(10), to: {
                log.subscriptions += 1
                return AsyncThrowingStream<Int, Error> { $0.finish(throwing: Failure()) }
            }) { _ in }
        }
        #expect(await eventually { log.subscriptions >= 2 })

        task.cancel()
        await task.value
        let afterCancel = log.subscriptions
        try? await Task.sleep(for: .milliseconds(50))

        #expect(log.subscriptions == afterCancel)
    }
}
