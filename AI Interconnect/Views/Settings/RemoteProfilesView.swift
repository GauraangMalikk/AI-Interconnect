//
//  RemoteProfilesView.swift
//  AI Interconnect
//
//  Lists all remote-LLM profiles. Tap one to select it as active; tap the
//  pencil to edit; swipe to delete; tap + to add a new blank profile.
//  All changes persist immediately — no Save button needed at the list level.
//

import SwiftUI

struct RemoteProfilesView: View {
    @Environment(AppState.self) private var appState
    @State private var editingProfile: RemoteProfile?
    @State private var showingAdd = false

    var body: some View {
        let store = appState.remoteProfileStore
        List {
            Section {
                ForEach(store.profiles) { profile in
                    profileRow(profile, store: store)
                }
                .onDelete { offsets in
                    store.delete(at: offsets)
                    Task { await appState.applySettings() }
                }
            } header: {
                Text("Tap a profile to make it active · Swipe to delete")
                    .textCase(nil)
            }
        }
        .navigationTitle("Remote LLM Profiles")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingAdd = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(item: $editingProfile) { profile in
            RemoteProfileEditView(profile: profile) { updated in
                store.upsert(updated)
                Task { await appState.applySettings() }
            }
        }
        .sheet(isPresented: $showingAdd) {
            RemoteProfileEditView(
                profile: RemoteProfile(name: "", baseURL: "", modelName: "", format: .openAI)
            ) { newProfile in
                store.upsert(newProfile)
                store.selectedProfileID = newProfile.id
                Task { await appState.applySettings() }
            }
        }
    }

    @ViewBuilder
    private func profileRow(_ profile: RemoteProfile, store: RemoteProfileStore) -> some View {
        HStack(spacing: 12) {
            Button {
                store.selectedProfileID = profile.id
                Task { await appState.applySettings() }
            } label: {
                Image(systemName: profile.id == store.selectedProfileID
                      ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(profile.id == store.selectedProfileID ? .green : .secondary)
                    .font(.title3)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(profile.name).font(.headline)
                Text(profile.baseURL.isEmpty ? "No URL configured" : profile.baseURL)
                    .font(.caption).foregroundStyle(.secondary)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(profile.modelName.isEmpty ? "no model" : profile.modelName)
                        .font(.caption2).foregroundStyle(.tertiary)
                    Text("·").font(.caption2).foregroundStyle(.tertiary)
                    Text(profile.format.displayName)
                        .font(.caption2).foregroundStyle(.tertiary)
                    if !profile.apiKey.isEmpty {
                        Text("· key set")
                            .font(.caption2).foregroundStyle(.green)
                    }
                }
            }

            Spacer()

            Button {
                editingProfile = profile
            } label: {
                Image(systemName: "pencil.circle")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Edit sheet

struct RemoteProfileEditView: View {
    @State var profile: RemoteProfile
    let onSave: (RemoteProfile) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("e.g. Ollama", text: $profile.name)
                }

                Section {
                    TextField("Base URL", text: $profile.baseURL)
                        #if os(iOS)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        #endif
                    TextField("Model name", text: $profile.modelName)
                        #if os(iOS)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        #endif
                } header: {
                    Text("Endpoint")
                } footer: {
                    endpointHint
                }

                Section("API key (optional for Ollama / LM Studio)") {
                    SecureField("sk-... or leave blank", text: $profile.apiKey)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        #endif
                }

                Section("Wire format") {
                    Picker("Format", selection: $profile.format) {
                        ForEach(RemoteAPIFormat.allCases) { fmt in
                            Text(fmt.displayName).tag(fmt)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text(profile.format.hint)
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(profile.name.isEmpty ? "New Profile" : profile.name)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(profile)
                        dismiss()
                    }
                    .disabled(profile.name.trimmingCharacters(in: .whitespaces).isEmpty
                              || profile.baseURL.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    @ViewBuilder
    private var endpointHint: some View {
        switch profile.format {
        case .openAI:
            Text("Ollama: http://mac-ip:11434/v1  ·  LM Studio: http://mac-ip:1234/v1  ·  OpenAI: https://api.openai.com/v1")
        case .anthropic:
            Text("Claude: https://api.anthropic.com/v1")
        }
    }
}
