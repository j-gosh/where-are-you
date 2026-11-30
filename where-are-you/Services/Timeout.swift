//
//  Timeout.swift
//  where-are-you
//

import Foundation
import Synchronization

/// Thrown by `withTimeout` when the operation takes too long.
struct TimeoutError: Error {}

/// Waits at most `timeout` for `operation`, then throws `TimeoutError`.
///
/// This stops waiting without stopping the work. Firestore writes only finish once the server
/// confirms them, so offline they wait indefinitely and ignore cancellation; the write stays
/// queued and Firestore sends it when the device is back online.
func withTimeout<Value: Sendable>(_ timeout: Duration, _ operation: @escaping @Sendable () async throws -> Value) async throws -> Value {
    let race = Race<Value>()
    let timer = Task {
        try await Task.sleep(for: timeout)
        race.finish(.failure(TimeoutError()))
    }
    Task {
        do {
            race.finish(.success(try await operation()))
        } catch {
            race.finish(.failure(error))
        }
        timer.cancel()
    }
    return try await withTaskCancellationHandler {
        try await withCheckedThrowingContinuation { race.start($0) }
    } onCancel: {
        timer.cancel()
        race.finish(.failure(CancellationError()))
    }
}

/// Resumes a continuation with whichever result arrives first, even one that arrives before
/// the continuation does.
private final class Race<Value: Sendable>: Sendable {
    private enum State {
        case waiting(CheckedContinuation<Value, Error>?)
        case finished(Result<Value, Error>)
        case resumed
    }

    private let state = Mutex<State>(.waiting(nil))

    func start(_ continuation: CheckedContinuation<Value, Error>) {
        let early: Result<Value, Error>? = state.withLock { state in
            guard case .finished(let result) = state else {
                state = .waiting(continuation)
                return nil
            }
            state = .resumed
            return result
        }
        if let early {
            continuation.resume(with: early)
        }
    }

    func finish(_ result: Result<Value, Error>) {
        let continuation: CheckedContinuation<Value, Error>? = state.withLock { state in
            switch state {
            case .waiting(let continuation?):
                state = .resumed
                return continuation
            case .waiting(nil):
                state = .finished(result)
                return nil
            case .finished, .resumed:
                return nil
            }
        }
        continuation?.resume(with: result)
    }
}
