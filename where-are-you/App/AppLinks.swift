//
//  AppLinks.swift
//  where-are-you
//

import Foundation

/// Links and version details set per build in Config/Shared.xcconfig (or Local.xcconfig),
/// through Config/App-Info.plist.
enum AppLinks {
    /// `nil` when PRIVACY_POLICY_URL isn't set.
    static func privacyPolicy(in bundle: Bundle = .main) -> URL? {
        url(forInfoKey: "WAYPrivacyPolicyURL", in: bundle)
    }

    /// `nil` when SUPPORT_URL isn't set.
    static func support(in bundle: Bundle = .main) -> URL? {
        url(forInfoKey: "WAYSupportURL", in: bundle)
    }

    /// "1.0 (12)".
    static func version(in bundle: Bundle = .main) -> String {
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(version) (\(build))"
    }

    private static func url(forInfoKey key: String, in bundle: Bundle) -> URL? {
        (bundle.object(forInfoDictionaryKey: key) as? String)
            .flatMap { $0.isEmpty ? nil : URL(string: $0) }
    }
}
