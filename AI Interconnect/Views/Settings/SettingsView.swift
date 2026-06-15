//
//  SettingsView.swift
//  AI Interconnect
//
//  Hub connection + inference configuration. Connection changes apply on "Apply";
//  backend/model changes apply immediately.
//

import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var appState

    @State private var testing = false
    @State private var testResult: TestResult?

    private enum TestResult: Equatable {
        case success(String)
        case failure(String)
    }

    var body: some View {
        @Bindable var settings = appState.settings

        NavigationStack {
            Form {
                Section("AIOS Hub") {
                    TextField("Base URL", text: $settings.baseURLString)
                        #if os(iOS)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        #endif
                    SecureField("API token (optional)", text: $settings.token)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        #endif

                    Button {
                        runTest()
                    } label: {
                        HStack {
                            if testing { ProgressView().controlSize(.small) }
                            Text("Test Connection")
                        }
                    }
                    .disabled(testing || settings.baseURL == nil)

                    switch testResult {
                    case .success(let message):
                        Label(message, systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.caption)
                    case .failure(let message):
                        Label(message, systemImage: "xmark.circle.fill").foregroundStyle(.red).font(.caption)
                    case .none:
                        EmptyView()
                    }

                    if settings.baseURL == nil {
                        Label("URL must include scheme and host, e.g. http://127.0.0.1:8088", systemImage: "exclamationmark.triangle")
                            .font(.caption).foregroundStyle(.orange)
                    }
                }

                Section("Inference") {
                    Picker("Backend", selection: $settings.selectedBackend) {
                        ForEach(InferenceBackend.allCases) { backend in
                            Text(backend.displayName).tag(backend)
                        }
                    }
                    Picker("MLX model", selection: $settings.mlxModelID) {
                        ForEach(MLXModelChoice.presets, id: \.id) { model in
                            Text("\(model.displayName) · ~\(model.approxSizeMB) MB").tag(model.id)
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("System prompt").font(.caption).foregroundStyle(.secondary)
                        TextEditor(text: $settings.systemPrompt)
                            .frame(minHeight: 80)
                            .font(.callout)
                    }
                }

                Section("Remote LLM") {
                    NavigationLink(destination: RemoteProfilesView()) {
                        HStack {
                            Text("Profiles")
                            Spacer()
                            if let active = appState.remoteProfileStore.activeProfile {
                                Text(active.name)
                                    .foregroundStyle(.secondary)
                                    .font(.callout)
                            }
                        }
                    }
                }

                Section("Local backends") {
                    ForEach(InferenceBackend.allCases) { backend in
                        HStack {
                            Label(backend.displayName, systemImage: backend.systemImage)
                            Spacer()
                            Text(TopologyView.availabilityText(appState.coordinator.availability[backend]))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                }

                Section {
                    Text("AI Interconnect is the Apple-side node of AIOS. Inference runs locally; the hub is only contacted for device/scene control. CloudKit and push are disabled by design.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Apply") {
                        Task {
                            await appState.applySettings()
                            await appState.hub.refreshAll()
                        }
                    }
                }
            }
            .onChange(of: settings.selectedBackend) { _, _ in
                Task { await appState.applySettings() }
            }
            .onChange(of: settings.mlxModelID) { _, _ in
                Task { await appState.applySettings() }
            }
            .task { await appState.coordinator.refreshAvailability() }
        }
    }

    private func runTest() {
        testing = true
        testResult = nil
        Task {
            let result = await appState.testConnection()
            switch result {
            case .success(let status):
                testResult = .success("Connected to \(status.name) · \(status.dryRun ? "dry-run" : "control enabled")")
            case .failure(let error):
                testResult = .failure(error.errorDescription ?? "Failed")
            }
            testing = false
        }
    }
}
