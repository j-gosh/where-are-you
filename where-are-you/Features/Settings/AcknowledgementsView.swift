//
//  AcknowledgementsView.swift
//  where-are-you
//

import SwiftUI

/// The open-source libraries built into the app, and their licenses. Keep in step with
/// Package.resolved when dependencies change.
struct AcknowledgementsView: View {
    private struct Library: Identifiable {
        let name: String
        let license: String
        let url: URL

        var id: String { name }
    }

    private static let libraries = [
        Library(name: "Firebase iOS SDK", license: "Apache 2.0", url: URL(string: "https://github.com/firebase/firebase-ios-sdk")!),
        Library(name: "Abseil", license: "Apache 2.0", url: URL(string: "https://github.com/abseil/abseil-cpp")!),
        Library(name: "App Check", license: "Apache 2.0", url: URL(string: "https://github.com/google/app-check")!),
        Library(name: "GoogleDataTransport", license: "Apache 2.0", url: URL(string: "https://github.com/google/GoogleDataTransport")!),
        Library(name: "GoogleUtilities", license: "Apache 2.0", url: URL(string: "https://github.com/google/GoogleUtilities")!),
        Library(name: "gRPC", license: "Apache 2.0", url: URL(string: "https://github.com/grpc/grpc")!),
        Library(name: "GTM Session Fetcher", license: "Apache 2.0", url: URL(string: "https://github.com/google/gtm-session-fetcher")!),
        Library(name: "Interop for Google SDKs", license: "Apache 2.0", url: URL(string: "https://github.com/google/interop-ios-for-google-sdks")!),
        Library(name: "LevelDB", license: "BSD 3-Clause", url: URL(string: "https://github.com/google/leveldb")!),
        Library(name: "nanopb", license: "zlib", url: URL(string: "https://github.com/nanopb/nanopb")!),
        Library(name: "Promises", license: "Apache 2.0", url: URL(string: "https://github.com/google/promises")!),
    ]

    var body: some View {
        List(Self.libraries) { library in
            Link(destination: library.url) {
                LabeledContent(library.name, value: library.license)
            }
        }
        .navigationTitle("Acknowledgements")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        AcknowledgementsView()
    }
}
#endif
