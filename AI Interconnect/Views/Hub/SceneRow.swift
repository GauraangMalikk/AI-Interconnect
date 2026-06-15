//
//  SceneRow.swift
//  AI Interconnect
//

import SwiftUI

struct SceneRow: View {
    @Environment(AppState.self) private var appState
    let scene: HubScene

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(scene.name).font(.headline)
                if !scene.triggers.isEmpty {
                    Text(scene.triggers.joined(separator: ", "))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Text("\(scene.steps.count) step\(scene.steps.count == 1 ? "" : "s")")
                    .font(.caption2).foregroundStyle(.tertiary)
            }
            Spacer()
            Button("Run") { Task { await appState.hub.runScene(scene) } }
                .buttonStyle(.borderedProminent)
        }
        .padding(.vertical, 2)
    }
}
