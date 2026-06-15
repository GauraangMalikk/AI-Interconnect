//
//  TokenSheet.swift
//  AI Interconnect
//
//  Prompts for the AIOS bearer token after a 401, then retries the load.
//

import SwiftUI

struct TokenSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var token = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("AIOS API Token") {
                    SecureField("Bearer token", text: $token)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        #endif
                }
                Section {
                    Text("The hub returned 401 Unauthorized. Paste the token configured for the hub (e.g. `sudo cat /etc/aios-hub/token`).")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Authentication")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        appState.settings.token = token
                        Task {
                            await appState.applySettings()
                            appState.hub.needsToken = false
                            await appState.hub.refreshAll()
                        }
                        dismiss()
                    }
                    .disabled(token.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .onAppear { token = appState.settings.token }
    }
}
