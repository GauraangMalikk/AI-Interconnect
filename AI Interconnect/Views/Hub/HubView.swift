//
//  HubView.swift
//  AI Interconnect
//
//  AIOS hub client: connection status, command bar, scenes/devices/screens, and a
//  recent-activity log. Prompts for a token on 401.
//

import SwiftUI

struct HubView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var hub = appState.hub
        NavigationStack {
            List {
                connectionSection(hub: hub)
                Section("Command") { CommandBar() }

                if !hub.scenes.isEmpty {
                    Section("Scenes") { ForEach(hub.scenes) { SceneRow(scene: $0) } }
                }
                if !hub.devices.isEmpty {
                    Section("Devices") { ForEach(hub.devices) { DeviceRow(device: $0) } }
                }
                if !hub.screens.isEmpty {
                    Section("Screens") { ForEach(hub.screens) { ScreenRow(screen: $0) } }
                }
                if !hub.activity.isEmpty {
                    Section("Activity") {
                        ForEach(hub.activity) { entry in activityRow(entry) }
                    }
                }
            }
            .navigationTitle("Hub")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await hub.refreshAll() }
                    } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                }
            }
            .refreshable { await hub.refreshAll() }
            .sheet(isPresented: $hub.needsToken) { TokenSheet() }
            .task { if hub.status == nil { await hub.refreshAll() } }
        }
    }

    @ViewBuilder
    private func connectionSection(hub: HubStore) -> some View {
        Section {
            if let status = hub.status {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(status.name).font(.headline)
                        Text(appState.settings.baseURLString)
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    badge(status.dryRun ? "dry-run" : "control", color: status.dryRun ? .orange : .green)
                }
                if status.authRequired {
                    Label("Token required", systemImage: "lock.fill").font(.caption).foregroundStyle(.secondary)
                }
                ForEach(status.issues, id: \.self) { issue in
                    Label(issue, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
                }
            } else if hub.isLoading {
                HStack { ProgressView().controlSize(.small); Text("Connecting…") }
            } else {
                Text("Not connected. Set the hub URL in Settings, then pull to refresh.")
                    .font(.callout).foregroundStyle(.secondary)
            }

            if let error = hub.lastError {
                Label(error, systemImage: "wifi.exclamationmark")
                    .font(.caption).foregroundStyle(.red)
            }
        } header: {
            Text("Connection")
        }
    }

    private func activityRow(_ entry: HubStore.ActivityEntry) -> some View {
        HStack(alignment: .top) {
            Image(systemName: entry.ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(entry.ok ? .green : .red)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title).font(.callout)
                Text(entry.detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if entry.dryRun { badge("dry-run", color: .orange) }
        }
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(color.opacity(0.18), in: Capsule())
            .foregroundStyle(color)
    }
}
