//
//  AppState.swift
//  AI Interconnect
//
//  Root object injected into the SwiftUI environment. Owns settings, the inference
//  coordinator, the hub client, and the per-tab stores, and keeps them in sync when
//  settings change.
//

import Foundation
import Observation

@MainActor
@Observable
final class AppState {
    let settings: SettingsStore
    let remoteProfileStore: RemoteProfileStore
    let coordinator: InferenceCoordinator
    let client: AIOSClient
    let chat: ChatStore
    let hub: HubStore
    let lineage: LineageStore

    private var appliedMLXModelID: String

    init() {
        let settings = SettingsStore()
        let remoteProfileStore = RemoteProfileStore()
        let coordinator = InferenceCoordinator(
            selected: settings.selectedBackend,
            mlxModel: settings.mlxModelChoice,
            remoteConfig: remoteProfileStore.activeEngineConfig
        )
        let client = AIOSClient()

        self.settings = settings
        self.remoteProfileStore = remoteProfileStore
        self.coordinator = coordinator
        self.client = client
        self.chat = ChatStore(coordinator: coordinator, systemPrompt: settings.systemPrompt)
        self.hub = HubStore(client: client)
        self.lineage = LineageStore()
        self.appliedMLXModelID = settings.mlxModelID

        coordinator.onSelectionChange = { [weak settings] backend in
            settings?.selectedBackend = backend
        }
    }

    /// First-run wiring: configure the client and probe backend availability.
    func bootstrap() async {
        await applySettings()
    }

    /// Push the current settings into the client + coordinator. Rebuilds engines
    /// only when the MLX model id changed (so a loaded model isn't discarded on
    /// unrelated changes like a token update).
    func applySettings() async {
        await client.configure(baseURL: settings.baseURL, token: settings.hasToken ? settings.token : nil)
        let remoteConfig = remoteProfileStore.activeEngineConfig
        if appliedMLXModelID != settings.mlxModelID {
            coordinator.rebuildEngines(mlxModel: settings.mlxModelChoice, remoteConfig: remoteConfig)
            appliedMLXModelID = settings.mlxModelID
        } else {
            coordinator.updateRemoteEngine(config: remoteConfig)
        }
        coordinator.selected = settings.selectedBackend
        chat.updateSystemPrompt(settings.systemPrompt)
        await coordinator.refreshAvailability()
    }

    /// Test connectivity to the hub using current settings.
    func testConnection() async -> Result<HubStatus, AIOSError> {
        await client.configure(baseURL: settings.baseURL, token: settings.hasToken ? settings.token : nil)
        do {
            let status = try await client.status()
            return .success(status)
        } catch let error as AIOSError {
            return .failure(error)
        } catch {
            return .failure(.transport(error.localizedDescription))
        }
    }
}
