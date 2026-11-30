//
//  UserFacingMessage.swift
//  Shared by the app and the Messages extension.
//

import Foundation
import WAYFirebase

/// The text to show for a failed action. SDK error text is never shown: it's technical and
/// untranslated. Log the original error where it's caught.
enum UserFacingMessage {
    static func text(for error: Error) -> String {
        switch BackendFailure(error) {
        case .offline:
            String(localized: "You're offline. Check your connection and try again.")
        case .permissionDenied:
            String(localized: "That isn't allowed anymore. If a friend removed you, ask them for a new invite.")
        case .signedOut:
            String(localized: "You've been signed out. Sign in again, then try once more.")
        case .other:
            // The app's own errors (InviteError, AlertServiceError, ...) already explain themselves.
            (error as? LocalizedError)?.errorDescription
                ?? String(localized: "Something went wrong. Please try again.")
        }
    }
}
