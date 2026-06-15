//
//  AI_InterconnectApp.swift
//  AI Interconnect
//
//  The Apple-side node of AIOS: local on-device inference (MLX / Apple Intelligence /
//  Core ML) plus a client for the AIOS hub.
//

import SwiftUI

@main
struct AI_InterconnectApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(appState)
                .task { await appState.bootstrap() }
        }
        #if os(macOS)
        .defaultSize(width: 1040, height: 720)
        #endif
    }
}
