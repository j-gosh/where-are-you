//
//  FriendsRepository.swift
//  where-are-you
//

import Foundation
import WAYCore

/// Friends and the actions on them, for one signed-in account.
@MainActor
protocol FriendsRepository: AnyObject {
    /// The full friend list immediately, then after every change. Finishes with an error if
    /// the source fails.
    func friends() -> AsyncThrowingStream<[Friend], Error>
    func createInvite() async throws -> InviteLink
    /// Withdraws an invite the user created but never sent.
    func deleteInvite(_ link: InviteLink) async throws
    func acceptInvite(_ link: InviteLink) async throws
    func removeFriend(_ id: Friend.ID) async throws
    /// The user compared security codes with this friend and they matched.
    func markKeyVerified(_ id: Friend.ID) throws
    /// Accepts a friend's changed key without comparing codes.
    func acceptKeyChange(_ id: Friend.ID) throws
    /// Re-seals the user's profile for every friend, after the user edits it.
    func shareProfile(_ profile: Profile) async
}
