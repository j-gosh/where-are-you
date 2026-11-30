//
//  AccountProvider.swift
//  where-are-you
//

import Foundation
import UIKit
import WAYCore

/// The signed-in account for services that also run without any UI: location sharing and
/// alerts, after iOS relaunches the app in the background for a location or region event.
@MainActor
final class AccountProvider {
    /// Set by `SessionModel` once setup finishes; `nil` when signed out.
    private(set) var account: Account?
    private var observers: [(Account?) -> Void] = []

    private let auth: AuthBackend
    private let accounts: AccountBackend
    private let keyStore: KeyStore

    init(auth: AuthBackend, accounts: AccountBackend, keyStore: KeyStore) {
        self.auth = auth
        self.accounts = accounts
        self.keyStore = keyStore
    }

    /// Calls `observer` now and whenever the session's account changes.
    func observe(_ observer: @escaping (Account?) -> Void) {
        observers.append(observer)
        observer(account)
    }

    func set(_ account: Account?) {
        self.account = account
        for observer in observers {
            observer(account)
        }
    }

    /// The account, loading it directly when no UI has run yet (a background launch). Doesn't
    /// notify observers: those start listeners meant for the foreground.
    func load() async throws -> Account? {
        if let account {
            return account
        }
        guard let uid = await firstValue(of: auth.userIDs()) ?? nil else { return nil }
        return try await AccountLoader.loadExisting(uid: uid, keyStore: keyStore, accounts: accounts)
    }
}

/// The first element of a stream, or `nil` if it ends first.
func firstValue<Values: AsyncSequence>(of values: Values) async rethrows -> Values.Element? {
    for try await value in values {
        return value
    }
    return nil
}

/// Asks iOS for extra time to finish work that started in the background.
@MainActor
final class BackgroundTask {
    /// iOS gives about 30 seconds; stop waiting a little before that.
    static let defaultTimeout: Duration = .seconds(25)

    private var identifier = UIBackgroundTaskIdentifier.invalid

    private init() {}

    /// Runs `work` with extra background time. Stops waiting for it after `timeout`, or sooner
    /// if iOS ends the time early, and then throws. A Firestore write still in flight stays
    /// queued and is sent the next time the app runs online.
    static func run(_ name: String, timeout: Duration = defaultTimeout, _ work: @escaping @MainActor @Sendable () async throws -> Void) async throws {
        let backgroundTask = BackgroundTask()
        let running = Task { try await withTimeout(timeout, work) }
        backgroundTask.identifier = UIApplication.shared.beginBackgroundTask(withName: name) {
            // iOS suspends the app once this returns, so end the task now.
            MainActor.assumeIsolated {
                running.cancel()
                backgroundTask.end()
            }
        }
        defer { backgroundTask.end() }
        try await running.value
    }

    private func end() {
        guard identifier != .invalid else { return }
        UIApplication.shared.endBackgroundTask(identifier)
        identifier = .invalid
    }
}
