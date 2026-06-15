//
//  BackendPicker.swift
//  AI Interconnect
//
//  Lets the user pick the local inference backend, with a live availability hint
//  per option. Maps each backend to its AIOS compatibility label.
//

import SwiftUI

struct BackendPicker: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        let coordinator = appState.coordinator
        Menu {
            ForEach(InferenceBackend.allCases) { backend in
                Button {
                    coordinator.selected = backend
                } label: {
                    if backend == coordinator.selected {
                        Label(menuTitle(backend), systemImage: "checkmark")
                    } else {
                        Text(menuTitle(backend))
                    }
                }
            }
        } label: {
            Label(coordinator.selected.displayName, systemImage: coordinator.selected.systemImage)
                .font(.callout)
        }
        .menuStyle(.borderlessButton)
    }

    private func menuTitle(_ backend: InferenceBackend) -> String {
        let availability = appState.coordinator.availability[backend]
        let suffix: String
        switch availability {
        case .available: suffix = " · ready"
        case .requiresDownload: suffix = " · needs download"
        case .unavailable: suffix = " · unavailable"
        case .none: suffix = ""
        }
        return backend.displayName + suffix
    }
}
