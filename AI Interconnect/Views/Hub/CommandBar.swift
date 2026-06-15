//
//  CommandBar.swift
//  AI Interconnect
//

import SwiftUI

struct CommandBar: View {
    @Environment(AppState.self) private var appState
    @State private var text = ""

    var body: some View {
        HStack(spacing: 8) {
            TextField("Natural-language command, e.g. \"breakfast\"", text: $text)
                .textFieldStyle(.roundedBorder)
                .onSubmit(send)
            Button("Send", action: send)
                .buttonStyle(.borderedProminent)
                .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    private func send() {
        let value = text
        text = ""
        Task { await appState.hub.sendCommand(value) }
    }
}
