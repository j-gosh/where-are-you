//
//  ErrorMessageTests.swift
//  where-are-youTests
//

import Foundation
import Testing
import WAYCore
import WAYFirebase
@testable import where_are_you

struct ErrorMessageTests {
    // The SDKs' error domains, spelled out so the tests don't need to link Firebase.
    @Test(arguments: [
        (NSURLErrorDomain, NSURLErrorNotConnectedToInternet, BackendFailure.offline),
        ("FIRFirestoreErrorDomain", 14, .offline),
        ("com.firebase.functions", 4, .offline),
        ("FIRAuthErrorDomain", 17020, .offline),
        ("FIRFirestoreErrorDomain", 7, .permissionDenied),
        ("com.firebase.functions", 7, .permissionDenied),
        ("com.firebase.functions", 16, .signedOut),
        ("FIRAuthErrorDomain", 17021, .signedOut),
        ("FIRFirestoreErrorDomain", 13, .other),
        ("SomethingElse", 14, .other),
    ])
    func classifiesBackendErrors(domain: String, code: Int, expected: BackendFailure) {
        #expect(BackendFailure(NSError(domain: domain, code: code)) == expected)
    }

    @Test func neverShowsSDKErrorText() {
        let error = NSError(domain: "FIRFirestoreErrorDomain", code: 13, userInfo: [NSLocalizedDescriptionKey: "INTERNAL: grpc failure"])
        #expect(UserFacingMessage.text(for: error) == String(localized: "Something went wrong. Please try again."))
    }

    @Test func appErrorsExplainThemselves() {
        #expect(UserFacingMessage.text(for: InviteError.ownInvite) == InviteError.ownInvite.errorDescription)
    }

    @Test func offlineHasItsOwnMessage() {
        let error = NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet)
        #expect(UserFacingMessage.text(for: error) == String(localized: "You're offline. Check your connection and try again."))
    }
}
