//
//  RemoteProfileStore.swift
//  AI Interconnect
//
//  Persists remote-LLM profiles to UserDefaults as JSON. Every mutation
//  auto-saves — no explicit "Save" needed. On first launch, four default
//  profiles are created (Ollama, LM Studio, Claude, OpenAI).
//

import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class RemoteProfileStore {
    private static let profilesKey  = "remote.profiles.v3"
    private static let selectedKey  = "remote.selectedProfileID.v3"

    var profiles: [RemoteProfile] {
        didSet { persist() }
    }

    var selectedProfileID: UUID? {
        didSet { persist() }
    }

    /// The currently active profile (falls back to the first profile if none selected).
    var activeProfile: RemoteProfile? {
        profiles.first(where: { $0.id == selectedProfileID }) ?? profiles.first
    }

    /// Engine config derived from the active profile.
    var activeEngineConfig: RemoteEngineConfig {
        guard let p = activeProfile else {
            return RemoteEngineConfig(baseURL: "", apiKey: "", modelName: "", format: .openAI)
        }
        return p.engineConfig
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.profilesKey),
           let saved = try? JSONDecoder().decode([RemoteProfile].self, from: data), !saved.isEmpty {
            self.profiles = saved
        } else {
            self.profiles = RemoteProfile.defaultProfiles()
        }
        if let str = UserDefaults.standard.string(forKey: Self.selectedKey),
           let id = UUID(uuidString: str) {
            self.selectedProfileID = id
        } else {
            self.selectedProfileID = profiles.first?.id
        }
    }

    /// Insert or update a profile (matched by id).
    func upsert(_ profile: RemoteProfile) {
        if let index = profiles.firstIndex(where: { $0.id == profile.id }) {
            profiles[index] = profile
        } else {
            profiles.append(profile)
        }
    }

    func delete(at offsets: IndexSet) {
        profiles.remove(atOffsets: offsets)
        if let sel = selectedProfileID, !profiles.contains(where: { $0.id == sel }) {
            selectedProfileID = profiles.first?.id
        }
    }

    // MARK: - Persistence

    private func persist() {
        if let data = try? JSONEncoder().encode(profiles) {
            UserDefaults.standard.set(data, forKey: Self.profilesKey)
        }
        UserDefaults.standard.set(selectedProfileID?.uuidString, forKey: Self.selectedKey)
    }
}
