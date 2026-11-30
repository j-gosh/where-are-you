//
//  KeychainKeyStoreTests.swift
//  where-are-youTests
//
//  Runs in the hosted app on the simulator: `swift test` on macOS has no Keychain entitlements.
//

import Foundation
import Testing
import WAYCore

@Suite(.serialized)
struct KeychainKeyStoreTests {
    /// A unique service per test, so runs never see each other's items.
    private func makeStore(synchronizable: Bool) -> KeychainKeyStore {
        KeychainKeyStore(service: "WhereAreYou.Tests.\(UUID().uuidString)", synchronizable: synchronizable)
    }

    @Test(arguments: [false, true])
    func savesLoadsAndDeletes(synchronizable: Bool) throws {
        let store = makeStore(synchronizable: synchronizable)
        defer { try? store.deleteIdentityKey(for: "alice") }

        #expect(try store.identityKey(for: "alice") == nil)

        let created = try store.loadOrCreateIdentityKey(for: "alice")
        #expect(created.isNew)
        #expect(try store.identityKey(for: "alice")?.publicIdentity == created.key.publicIdentity)

        try store.deleteIdentityKey(for: "alice")
        #expect(try store.identityKey(for: "alice") == nil)
    }

    @Test func savingAgainReplacesTheKey() throws {
        let store = makeStore(synchronizable: true)
        defer { try? store.deleteIdentityKey(for: "alice") }

        try store.save(IdentityKey.generate(), for: "alice")
        let replacement = IdentityKey.generate()
        try store.save(replacement, for: "alice")

        #expect(try store.identityKey(for: "alice")?.publicIdentity == replacement.publicIdentity)
    }

    @Test func accountsAreSeparate() throws {
        let store = makeStore(synchronizable: true)
        defer {
            try? store.deleteIdentityKey(for: "alice")
            try? store.deleteIdentityKey(for: "bob")
        }

        let alice = try store.loadOrCreateIdentityKey(for: "alice").key
        let bob = try store.loadOrCreateIdentityKey(for: "bob").key

        #expect(alice.publicIdentity != bob.publicIdentity)
        try store.deleteIdentityKey(for: "bob")
        #expect(try store.identityKey(for: "alice")?.publicIdentity == alice.publicIdentity)
    }

    @Test func deletingPinsRemovesThemForOneAccountOnly() throws {
        let pins = KeychainPinnedKeyStore(service: "WhereAreYou.Tests.\(UUID().uuidString)", synchronizable: false)
        defer {
            try? pins.deletePins(for: "alice")
            try? pins.deletePins(for: "bob")
        }
        let pin = PinnedKey(keyId: "key", trust: .compared)
        try pins.setPin(pin, forFriend: "carol", account: "alice")
        try pins.setPin(pin, forFriend: "carol", account: "bob")

        try pins.deletePins(for: "alice")
        try pins.deletePins(for: "alice")

        #expect(try pins.pins(for: "alice").isEmpty)
        #expect(try pins.pins(for: "bob")["carol"] == pin)
    }

    @Test func deletingMissingKeyIsNotAnError() throws {
        try makeStore(synchronizable: true).deleteIdentityKey(for: "nobody")
    }
}
