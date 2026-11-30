//
//  LocationAccessButton.swift
//  where-are-you
//

import SwiftUI

/// Asks for Always location access, or opens Settings once iOS won't ask again. Hidden when
/// there's nothing the user can do: already Always, or restricted by the device's owner.
struct LocationAccessButton: View {
    /// The title when location access is While Using and needs upgrading to Always.
    let upgradeTitle: LocalizedStringKey

    @Environment(LocationService.self) private var locationService
    @Environment(\.openURL) private var openURL

    var body: some View {
        switch locationService.authorization {
        case .always, .restricted:
            EmptyView()
        case .notDetermined:
            button("Allow Location Access")
        case .denied:
            button("Turn On Location Access in Settings")
        case .whenInUse:
            button(upgradeTitle)
        }
    }

    private func button(_ title: LocalizedStringKey) -> some View {
        Button(title) {
            if locationService.canAskForAlways {
                locationService.requestAlwaysAuthorization()
            } else if let url = URL(string: UIApplication.openSettingsURLString) {
                openURL(url)
            }
        }
    }
}
