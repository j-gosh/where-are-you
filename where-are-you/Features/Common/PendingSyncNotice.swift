//
//  PendingSyncNotice.swift
//  where-are-you
//

import SwiftUI

/// A form section saying that changes are saved on this device and will sync once there's a
/// connection. Empty when nothing is waiting.
struct PendingSyncNotice: View {
    @Environment(SharingService.self) private var sharing
    @Environment(AlertService.self) private var alerts

    var body: some View {
        if sharing.pendingWrites.isWaiting || alerts.pendingWrites.isWaiting {
            Section {
                Label("Waiting for a connection. Your changes are saved on this device and will sync when you're back online.", systemImage: "icloud.slash")
                    .foregroundStyle(.secondary)
            }
            .accessibilityIdentifier("pendingSyncNotice")
        }
    }
}
