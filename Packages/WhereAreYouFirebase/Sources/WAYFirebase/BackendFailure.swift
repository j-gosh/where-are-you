//
//  BackendFailure.swift
//  WAYFirebase
//

import FirebaseAuth
import FirebaseFirestore
import FirebaseFunctions
import Foundation

/// What went wrong with a Firebase call, so the app can explain it in its own words instead of
/// showing SDK error text.
public enum BackendFailure: Sendable, Equatable {
    /// No connection, or the server didn't answer in time.
    case offline
    /// The server refused the request, e.g. after the other person removed the friendship.
    case permissionDenied
    /// The sign-in is missing or expired.
    case signedOut
    /// Anything else, or an error that didn't come from Firebase or the network.
    case other

    public init(_ error: Error) {
        let error = error as NSError
        switch error.domain {
        case NSURLErrorDomain:
            self = .offline
        case FirestoreErrorDomain, FunctionsErrorDomain:
            // Both report gRPC status codes.
            self = switch FunctionsErrorCode(rawValue: error.code) {
            case .unavailable?, .deadlineExceeded?: .offline
            case .permissionDenied?: .permissionDenied
            case .unauthenticated?: .signedOut
            default: .other
            }
        case AuthErrors.domain:
            self = switch AuthErrorCode(rawValue: error.code) {
            case .networkError?: .offline
            case .userTokenExpired?, .invalidUserToken?, .userNotFound?, .requiresRecentLogin?: .signedOut
            default: .other
            }
        default:
            self = .other
        }
    }
}
