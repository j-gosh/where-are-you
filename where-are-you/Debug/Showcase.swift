//
//  Showcase.swift
//  where-are-you
//

#if DEBUG
import Foundation
import OSLog
import WAYCore

/// Rich fake data for README screenshots and previews: friends around San Francisco in every
/// state the UI shows, location sharing on, and alerts in both directions. Run the app with
/// `UITEST_FAKE_SERVICES=1` and `UITEST_SESSION=showcase` to use it.
///
/// The friends live in Preview Content/showcase.json; the IDs here must match it.
enum Showcase {
    static let olivia = "showcase-olivia"
    static let maya = "showcase-maya"
    static let noah = "showcase-noah"
    static let ethan = "showcase-ethan"
    static let liam = "showcase-liam"
    static let sophia = "showcase-sophia"
    static let aria = "showcase-aria"
    static let brett = "showcase-brett"

    static let friendIDs: Set<String> = [olivia, maya, noah, ethan, liam, sophia, aria, brett]

    static let profile = Profile(displayName: "Alex Morgan", avatar: Avatar(emoji: "😎", color: .blue))

    static var identities: [String: PublicIdentity] {
        FixtureFriendsBackend.identities(of: friendIDs)
    }

    /// One showcase friend, for previews that take a `Friend` directly.
    static func friend(_ id: String) -> Friend? {
        do {
            return try FriendFixture.load("showcase", now: .now).first { $0.id == id }
        } catch {
            Logger.friends.error("Loading the showcase friends failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// A friend who accepted an invite but hasn't shared their profile yet. Not in the list;
    /// for the friend detail preview of that state.
    static let connecting = Friend(
        id: "showcase-connecting",
        displayName: "Friend",
        avatar: Avatar(emoji: nil, color: .blue),
        identity: FriendFixture.fixtureIdentity(for: "showcase-connecting"),
        keyStatus: .trusted(.invite),
        problem: .waitingForProfile
    )

    /// An invite from Olivia, for the accept-invite preview.
    static var invite: InviteLink? {
        guard let identity = FriendFixture.fixtureIdentity(for: olivia) else { return nil }
        do {
            return try InviteLink(token: InviteLink.generateToken(), inviterKeyId: identity.keyId, inviterName: "Olivia Bennett")
        } catch {
            Logger.friends.error("Making the showcase invite failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// Stores the user's sharing settings, alert preferences, and alerts in both directions.
    static func seed(_ backend: InMemorySharingAndAlerts, account: Account, deviceId: String?) {
        let now = Date.now
        var requests: [AlertRequestDocument] = []

        // Alerts the user set on friends, sealed with the user's key.
        let setByUser: [(target: String, request: AlertRequest)] = [
            (olivia, AlertRequest(id: "showcase-alert-olivia-home", placeName: "Home", latitude: 37.7613, longitude: -122.4216, radius: 150, trigger: .arrive)),
            (olivia, AlertRequest(id: "showcase-alert-olivia-work", placeName: "Work", latitude: 37.7897, longitude: -122.3972, radius: 200, trigger: .leave)),
            (maya, AlertRequest(id: "showcase-alert-maya-gym", placeName: "the Gym", latitude: 37.7715, longitude: -122.4544, radius: 100, trigger: .arrive)),
        ]
        for (target, request) in setByUser {
            guard let identity = FriendFixture.fixtureIdentity(for: target) else { continue }
            append(&requests, createdAt: now) {
                try AlertPlanner.requestDocument(request, from: account, to: target, identity: identity)
            }
        }

        // Alerts friends set on the user, sealed with their fixture keys.
        let setOnUser: [(requester: String, request: AlertRequest)] = [
            (olivia, AlertRequest(id: "showcase-alert-on-me-home", placeName: "Home", latitude: 37.7749, longitude: -122.4194, radius: 150, trigger: .arrive)),
            (liam, AlertRequest(id: "showcase-alert-on-me-work", placeName: "Work", latitude: 37.7946, longitude: -122.3999, radius: 200, trigger: .leave)),
        ]
        for (requester, request) in setOnUser {
            guard let key = FriendFixture.fixtureKey(for: requester) else { continue }
            let friend = Account(uid: requester, identity: key, profile: Profile(displayName: "Friend", avatar: Avatar(emoji: nil, color: .blue)))
            append(&requests, createdAt: now) {
                try AlertPlanner.requestDocument(request, from: friend, to: account.uid, identity: account.identity.publicIdentity)
            }
        }

        backend.seed(
            settings: SharingSettings(isEnabled: true, friendUIDs: [olivia, maya, noah, liam, ethan], activeDeviceId: deviceId),
            preferences: AlertPreferences(mutedAlertSenders: [aria]),
            requests: requests,
            for: account.uid
        )
    }

    /// Adds a document, a day older than the one before. Logs and skips one that can't be made.
    private static func append(_ requests: inout [AlertRequestDocument], createdAt now: Date, _ make: () throws -> AlertRequestDocument) {
        do {
            var document = try make()
            document.createdAt = now.addingTimeInterval(-Double(requests.count + 1) * 24 * 60 * 60)
            requests.append(document)
        } catch {
            Logger.alerts.error("Sealing a showcase alert failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}

extension FixtureFriendsRepository {
    /// The friends in Preview Content/showcase.json.
    static func showcase() -> FixtureFriendsRepository {
        bundled("showcase")
    }
}

/// Street-level addresses for the showcase friends' places, so friend details look real.
struct ShowcaseAddressLookup: AddressLookup {
    private static let places: [(latitude: Double, longitude: Double, address: String)] = [
        (37.7596, -122.4269, "Dolores Park, San Francisco"),
        (37.7694, -122.4862, "Golden Gate Park, San Francisco"),
        (37.7955, -122.3937, "1 Ferry Building, San Francisco"),
        (37.8044, -122.2711, "Lake Merritt, Oakland"),
        (37.8715, -122.2730, "Shattuck Ave, Berkeley"),
        (37.4419, -122.1430, "Palo Alto, CA"),
        (37.8591, -122.4853, "Bridgeway, Sausalito"),
        (37.7749, -122.4194, "Market St, San Francisco"),
    ]

    /// The nearest known place within about 1 km, or `nil` like the real lookup in open country.
    func address(latitude: Double, longitude: Double) async throws -> String? {
        let nearest = Self.places.min { lhs, rhs in
            distanceSquared(lhs, latitude, longitude) < distanceSquared(rhs, latitude, longitude)
        }
        guard let nearest, distanceSquared(nearest, latitude, longitude) < 0.01 * 0.01 else { return nil }
        return nearest.address
    }

    private func distanceSquared(_ place: (latitude: Double, longitude: Double, address: String), _ latitude: Double, _ longitude: Double) -> Double {
        let dLat = place.latitude - latitude
        let dLon = place.longitude - longitude
        return dLat * dLat + dLon * dLon
    }
}
#endif
