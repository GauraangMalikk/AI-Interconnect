//
//  TopologyView.swift
//  AI Interconnect
//
//  Shows where this Apple node sits in the AIOS routing model and renders the hub's
//  reported topology (Lab/Home, Building, Internet) plus harnesses and local AI.
//

import SwiftUI

struct TopologyView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        let hub = appState.hub
        let coordinator = appState.coordinator

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    nodeCard(coordinator)

                    if let topology = hub.topology {
                        LayerCard(title: "Lab/Home OS (private)", accent: .green, value: topology.homeOS)
                        LayerCard(title: "Building OS (shared)", accent: .orange, value: topology.buildingOS)
                        LayerCard(title: "Internet AI (external)", accent: .red, value: topology.internetAI)

                        if let localAI = topology.localAI {
                            localAICard(localAI)
                        }

                        if !topology.harnesses.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Harnesses").font(.title3.bold())
                                ForEach(topology.harnesses) { harness in
                                    HarnessRow(harness: harness)
                                    Divider()
                                }
                            }
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.gray.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                        }
                    } else {
                        ContentUnavailableView(
                            "No topology loaded",
                            systemImage: "point.3.connected.trianglepath.dotted",
                            description: Text("Connect to the hub (Hub tab or Settings) to load its topology.")
                        )
                        .padding(.top, 40)
                    }
                }
                .padding()
            }
            .navigationTitle("Topology")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { Task { await hub.refreshAll() } } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                }
            }
            .task {
                await coordinator.refreshAvailability()
                if hub.topology == nil { await hub.refreshAll() }
            }
        }
    }

    private func nodeCard(_ coordinator: InferenceCoordinator) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "laptopcomputer.and.iphone")
                Text("This device · Apple node").font(.headline)
            }
            Text("Selected backend: \(coordinator.selected.displayName)  ·  AIOS label: \(coordinator.selected.aiosCompatibility)")
                .font(.caption).foregroundStyle(.secondary)

            VStack(spacing: 4) {
                ForEach(InferenceBackend.allCases) { backend in
                    HStack {
                        Label(backend.displayName, systemImage: backend.systemImage).font(.caption)
                        Spacer()
                        Text(Self.availabilityText(coordinator.availability[backend]))
                            .font(.caption2)
                            .foregroundStyle(Self.availabilityColor(coordinator.availability[backend]))
                    }
                }
            }
            .padding(.top, 4)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.blue.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
    }

    private func localAICard(_ localAI: LocalAIConfig) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Hub local AI").font(.headline)
            if let llm = localAI.llm {
                Text("LLM: \(llm.enabled ? "enabled" : "disabled") · \(llm.provider ?? "—") · \(llm.model ?? "—")")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let stt = localAI.speechToText {
                Text("Speech-to-text: \(stt.enabled ? "enabled" : "disabled") · \(stt.provider ?? "—")")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.gray.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
    }

    static func availabilityText(_ availability: BackendAvailability?) -> String {
        switch availability {
        case .available: return "ready"
        case .requiresDownload: return "needs download"
        case .unavailable(let reason): return reason
        case .none: return "unknown"
        }
    }

    static func availabilityColor(_ availability: BackendAvailability?) -> Color {
        switch availability {
        case .available: return .green
        case .requiresDownload: return .orange
        case .unavailable: return .secondary
        case .none: return .secondary
        }
    }
}
