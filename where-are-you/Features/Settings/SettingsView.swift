//
//  SettingsView.swift
//  where-are-you
//

import SwiftUI
import WAYCore

struct SettingsView: View {
    @Environment(SessionModel.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var isConfirmingDelete = false

    var body: some View {
        NavigationStack {
            Form {
                if let current = session.account {
                    Section {
                        NavigationLink {
                            ProfileEditorView(mode: .edit, initialProfile: current.profile)
                        } label: {
                            HStack(spacing: 12) {
                                AvatarView(avatar: current.profile.avatar, name: current.profile.displayName, size: 52)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(current.profile.displayName)
                                        .font(.headline)
                                    Text("Edit name and avatar")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .accessibilityIdentifier("editProfile")
                    }

                    PendingSyncNotice()
                    LocationSharingSection()
                    NotificationsSection()
                    AlertsOnYouSection()
                }

                Section("About") {
                    LabeledContent("Version", value: AppLinks.version())
                    if let keyId = session.account?.identity.publicIdentity.keyId {
                        NavigationLink("Encryption") {
                            EncryptionView(keyId: keyId)
                        }
                    }
                    if let url = AppLinks.privacyPolicy() {
                        Link("Privacy Policy", destination: url)
                    }
                    if let url = AppLinks.support() {
                        Link("Contact Support", destination: url)
                    }
                    NavigationLink("Acknowledgements") {
                        AcknowledgementsView()
                    }
                }

                Section {
                    Button("Sign Out") {
                        Task { await session.signOut() }
                    }
                    Button("Delete Account", role: .destructive) {
                        isConfirmingDelete = true
                    }
                } footer: {
                    if session.isUsingEmulator {
                        Text("Connected to the local Firebase emulators.")
                    }
                }
                .disabled(session.isWorking)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .overlay {
                if session.isWorking {
                    ProgressView()
                }
            }
            .confirmationDialog("Delete your account?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                Button("Delete Account", role: .destructive) {
                    Task { await session.deleteAccount() }
                }
            } message: {
                Text("This permanently deletes your profile, your friends list, and everything you've shared. You'll confirm with Apple first. It can't be undone.")
            }
            .sessionErrorAlert()
        }
    }
}

/// The master switch, which device shares, and the Always permission background sharing needs.
private struct LocationSharingSection: View {
    @Environment(SharingService.self) private var sharing
    @Environment(LocationService.self) private var locationService
    @State private var errorMessage: String?

    var body: some View {
        Section {
            Toggle("Share My Location", isOn: Binding(
                get: { sharing.settings.isEnabled },
                set: { isOn in
                    perform { try await sharing.setSharingEnabled(isOn) }
                    if isOn {
                        locationService.requestAlwaysAuthorization()
                    }
                }
            ))
            .accessibilityIdentifier("shareMyLocationToggle")

            if sharing.settings.isEnabled {
                LabeledContent("My Location", value: deviceDescription)
                if sharing.isThisDeviceActive {
                    LocationAccessButton(upgradeTitle: "Share in the Background")
                } else {
                    Button("Use This Device as My Location") {
                        perform { try await sharing.useThisDevice() }
                    }
                }
            }
        } header: {
            Text("Location Sharing")
        } footer: {
            Text(footer)
        }
        .errorAlert(title: "Couldn't Update Sharing", $errorMessage)
    }

    private var footer: String {
        if sharing.settings.isEnabled, sharing.isThisDeviceActive, let problem = locationService.authorization.sharingProblem {
            return problem
        }
        return String(localized: "Choose who sees your location from each friend's page. Locations are end-to-end encrypted.")
    }

    private var deviceDescription: String {
        switch sharing.settings.activeDeviceId {
        case nil: String(localized: "Not Set")
        case sharing.deviceId: String(localized: "This Device")
        default: String(localized: "Another Device")
        }
    }

    private func perform(_ action: @escaping () async throws -> Void) {
        Task {
            do {
                try await action()
            } catch {
                errorMessage = UserFacingMessage.text(for: error)
            }
        }
    }
}

/// Receiving alerts about friends, and the system notification permission.
private struct NotificationsSection: View {
    @Environment(AlertService.self) private var alerts
    @Environment(PushService.self) private var push
    @Environment(\.openURL) private var openURL
    @State private var errorMessage: String?

    var body: some View {
        Section {
            Toggle("Location Alerts", isOn: Binding(
                get: { alerts.preferences.receiveAlerts },
                set: { isOn in
                    Task {
                        do {
                            try await alerts.updatePreferences { $0.receiveAlerts = isOn }
                        } catch {
                            errorMessage = UserFacingMessage.text(for: error)
                        }
                    }
                }
            ))
            switch push.permission {
            case .notDetermined:
                Button("Allow Notifications") {
                    Task { await push.requestPermission() }
                }
            case .denied:
                Button("Turn On Notifications in Settings") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        openURL(url)
                    }
                }
            case .allowed:
                EmptyView()
            }
        } header: {
            Text("Notifications")
        } footer: {
            Text("Get notified when friends arrive at or leave places you choose. Notifications are decrypted on this device.")
        }
        .task { await push.refreshPermission() }
        .errorAlert(title: "Couldn't Update Notifications", $errorMessage)
    }
}

/// Alerts friends set on the user, which their device watches for.
private struct AlertsOnYouSection: View {
    @Environment(AlertService.self) private var alerts
    @Environment(FriendsStore.self) private var friendsStore
    @Environment(LocationService.self) private var locationService
    @State private var errorMessage: String?

    var body: some View {
        Section {
            Toggle("Allow Friends to Set Alerts", isOn: Binding(
                get: { alerts.preferences.allowAlertsOnMe },
                set: { isOn in
                    Task {
                        do {
                            try await alerts.updatePreferences { $0.allowAlertsOnMe = isOn }
                        } catch {
                            errorMessage = UserFacingMessage.text(for: error)
                        }
                    }
                }
            ))
            if alerts.alertsOnMe.isEmpty {
                Text("No one has set an alert on you.")
                    .foregroundStyle(.secondary)
            } else if alerts.preferences.allowAlertsOnMe, locationService.authorization != .always {
                // Region monitoring only runs with Always access.
                Label("These alerts only work when location access is set to Always.", systemImage: "exclamationmark.triangle")
                LocationAccessButton(upgradeTitle: "Allow Location Access Always")
            }
            ForEach(alerts.alertsOnMe) { alert in
                VStack(alignment: .leading, spacing: 2) {
                    Text(friendsStore.friend(id: alert.requesterUid)?.displayName ?? String(localized: "A friend"))
                        .font(.headline)
                    Text(alert.request.map(\.summary) ?? String(localized: "Couldn't read this alert."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .swipeActions {
                    Button("Remove", role: .destructive) {
                        Task {
                            do {
                                try await alerts.removeAlertOnMe(alert.id)
                            } catch {
                                errorMessage = UserFacingMessage.text(for: error)
                            }
                        }
                    }
                }
            }
        } header: {
            Text("Alerts on You")
        } footer: {
            if alerts.overLimitCount > 0 {
                Text("iOS can watch \(AlertPlanner.monitoringLimit) places at a time, so \(alerts.overLimitCount) of these aren't active. Remove some to activate the rest.")
            } else {
                Text("Your device tells these friends when you arrive or leave. Swipe to remove one.")
            }
        }
        .errorAlert(title: "Couldn't Update Alerts", $errorMessage)
    }
}

/// How the user's data is protected, and the ID of their key.
private struct EncryptionView: View {
    let keyId: String

    var body: some View {
        Form {
            Section {
                LabeledContent("Key ID") {
                    Text(keyId)
                        .font(.footnote.monospaced())
                        .textSelection(.enabled)
                }
            } footer: {
                Text("Your name, avatar, locations and alerts are encrypted on this device before they're sent, and only the friends you choose can read them. Your key reaches your other devices through iCloud Keychain.")
            }
        }
        .navigationTitle("Encryption")
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension LocationAuthorization {
    /// Why friends can't always see the user's location with this permission, or `nil`.
    var sharingProblem: String? {
        switch self {
        case .always:
            nil
        case .whenInUse:
            String(localized: "Friends only see updates while Where Are You is open. Allow location access \"Always\" to keep sharing in the background.")
        case .notDetermined:
            String(localized: "Allow location access so friends can see where you are.")
        case .denied:
            String(localized: "Location access is off for Where Are You, so friends can't see where you are.")
        case .restricted:
            String(localized: "Location access is restricted on this device, so friends can't see where you are.")
        }
    }
}

extension AlertRequest {
    /// "Arriving at Home": what the alert watches for.
    var summary: String {
        switch trigger {
        case .arrive: String(localized: "Arriving at \(placeName)")
        case .leave: String(localized: "Leaving \(placeName)")
        }
    }
}

#if DEBUG
#Preview {
    SettingsView()
        .previewDependencies()
        .previewFriends()
}
#endif
