//
//  ErrorAlert.swift
//  where-are-you
//

import SwiftUI

extension View {
    /// An alert for an optional message, shown while it's set. Build the message with
    /// `UserFacingMessage.text(for:)` rather than showing an error's own description.
    func errorAlert(title: LocalizedStringKey = "Something Went Wrong", _ message: Binding<String?>) -> some View {
        alert(
            title,
            isPresented: Binding(get: { message.wrappedValue != nil }, set: { if !$0 { message.wrappedValue = nil } })
        ) {
            Button("OK") {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }
}
