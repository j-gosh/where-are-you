//
//  CreateAlertView.swift
//  where-are-you
//

import MapKit
import SwiftUI
import WAYCore

/// "Notify me when Olivia arrives at/leaves …": pick a place on the map, a radius and a trigger.
struct CreateAlertView: View {
    let friend: Friend

    @Environment(AlertService.self) private var alerts
    @Environment(PushService.self) private var push
    @Environment(LocationService.self) private var locationService
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var position: MapCameraPosition
    /// The map's center, where the alert goes. `nil` until the map reports its first position.
    @State private var center: CLLocationCoordinate2D?
    @State private var radius: Double = 200
    @State private var trigger: AlertTrigger = .arrive
    @State private var placeName = ""
    @State private var isSaving = false
    @State private var errorMessage: String?

    /// - Parameter start: Where to open the map. `nil` starts at the user's location, if any.
    init(friend: Friend, start: CLLocationCoordinate2D?) {
        self.friend = friend
        _center = State(initialValue: start)
        _position = State(initialValue: start.map {
            .region(MKCoordinateRegion(center: $0, latitudinalMeters: 1_500, longitudinalMeters: 1_500))
        } ?? .userLocation(fallback: .automatic))
    }

    private var request: AlertRequest? {
        center.map {
            AlertRequest(id: "draft", placeName: placeName.trimmingCharacters(in: .whitespacesAndNewlines), latitude: $0.latitude, longitude: $0.longitude, radius: radius, trigger: trigger)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                notificationsNotice

                Section {
                    Map(position: $position) {
                        if let center {
                            MapCircle(center: center, radius: radius)
                                .foregroundStyle(.tint.opacity(0.2))
                                .stroke(.tint, lineWidth: 2)
                        }
                    }
                    .onMapCameraChange(frequency: .continuous) { context in
                        center = context.region.center
                    }
                    .overlay {
                        Image(systemName: "mappin")
                            .font(.title)
                            .foregroundStyle(.tint)
                            .offset(y: -12)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                    .frame(height: 260)
                    .listRowInsets(EdgeInsets())
                } footer: {
                    Text("Move the map to put the pin on the place.")
                }

                Section {
                    TextField("Place name, like Home", text: $placeName)
                        .accessibilityIdentifier("alertPlaceName")
                    Picker("Notify Me When \(friend.displayName)", selection: $trigger) {
                        Text("Arrives").tag(AlertTrigger.arrive)
                        Text("Leaves").tag(AlertTrigger.leave)
                    }
                    .pickerStyle(.segmented)
                    VStack(alignment: .leading) {
                        Text("Radius: \(Measurement(value: radius, unit: UnitLength.meters).formatted(.measurement(width: .abbreviated, usage: .road)))")
                        Slider(value: Binding(
                            get: { MapGeometry.sliderPosition(forAlertRadius: radius) },
                            set: { radius = MapGeometry.alertRadius(atSliderPosition: $0) }
                        ))
                        .accessibilityValue(Measurement(value: radius, unit: UnitLength.meters).formatted(.measurement(width: .wide, usage: .road)))
                    }
                } footer: {
                    Text("\(friend.displayName) will be told you set this alert and can remove it. Their phone checks the place, so the server never learns where it is.")
                }
            }
            .navigationTitle("Location Alert")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        Task { await save() }
                    }
                    .disabled((try? request?.validate()) == nil || isSaving)
                }
            }
            .errorAlert(title: "Couldn't Add Alert", $errorMessage)
            .task { await push.refreshPermission() }
        }
    }

    /// The alert saves either way, but the user won't hear about it.
    @ViewBuilder
    private var notificationsNotice: some View {
        if push.permission == .denied {
            Section {
                Label("Notifications are off for Where Are You, so you won't hear about this alert.", systemImage: "bell.slash")
                Button("Turn On Notifications in Settings") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        openURL(url)
                    }
                }
            }
        } else if !alerts.preferences.receiveAlerts {
            Section {
                Label("Location Alerts are turned off in Settings, so you won't hear about this alert.", systemImage: "bell.slash")
                Button("Turn On Location Alerts") {
                    Task {
                        do {
                            try await alerts.updatePreferences { $0.receiveAlerts = true }
                        } catch {
                            errorMessage = UserFacingMessage.text(for: error)
                        }
                    }
                }
            }
        }
    }

    private func save() async {
        guard let center else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            try await alerts.createAlert(on: friend, placeName: placeName, latitude: center.latitude, longitude: center.longitude, radius: radius, trigger: trigger)
            if push.permission == .notDetermined {
                await push.requestPermission()
            }
            dismiss()
        } catch {
            errorMessage = UserFacingMessage.text(for: error)
        }
    }
}

#if DEBUG
#Preview {
    if let olivia = Showcase.friend(Showcase.olivia) {
        CreateAlertView(friend: olivia, start: CLLocationCoordinate2D(latitude: 37.7613, longitude: -122.4216))
            .previewDependencies()
    }
}
#endif
