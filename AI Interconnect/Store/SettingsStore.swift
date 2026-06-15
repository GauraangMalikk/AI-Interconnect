//
//  SettingsStore.swift
//  AI Interconnect
//
//  User-facing configuration: AIOS hub base URL, bearer token (Keychain),
//  selected inference backend, and chosen MLX model. Plain values persist to
//  UserDefaults; the token persists to the Keychain.
//  Remote LLM profiles are managed separately by RemoteProfileStore.
//

import Foundation
import Observation

@MainActor
@Observable
final class SettingsStore {
    private enum Keys {
        static let baseURL      = "aios.baseURL"
        static let backend      = "inference.backend"
        static let mlxModelID   = "inference.mlxModelID"
        static let systemPrompt = "chat.systemPrompt"
    }

    private let defaults: UserDefaults

    var baseURLString: String {
        didSet { defaults.set(baseURLString, forKey: Keys.baseURL) }
    }

    var selectedBackend: InferenceBackend {
        didSet { defaults.set(selectedBackend.rawValue, forKey: Keys.backend) }
    }

    var mlxModelID: String {
        didSet { defaults.set(mlxModelID, forKey: Keys.mlxModelID) }
    }

    var systemPrompt: String {
        didSet { defaults.set(systemPrompt, forKey: Keys.systemPrompt) }
    }

    /// AIOS hub bearer token — stored in Keychain.
    var token: String {
        didSet { KeychainStore.writeToken(token) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.baseURLString = defaults.string(forKey: Keys.baseURL) ?? "http://127.0.0.1:8088"
        self.mlxModelID    = defaults.string(forKey: Keys.mlxModelID) ?? MLXModelChoice.platformDefault.id
        self.systemPrompt  = defaults.string(forKey: Keys.systemPrompt) ?? Conversation.defaultSystemPrompt
        self.token         = KeychainStore.readToken() ?? ""
        if let raw = defaults.string(forKey: Keys.backend),
           let backend = InferenceBackend(rawValue: raw) {
            self.selectedBackend = backend
        } else {
            #if os(macOS)
            self.selectedBackend = .mlx
            #else
            self.selectedBackend = .foundationModels
            #endif
        }
    }

    /// Parsed base URL, or nil if the string isn't a valid URL.
    var baseURL: URL? {
        let trimmed = baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), url.scheme != nil, url.host != nil else { return nil }
        return url
    }

    var hasToken: Bool {
        !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The MLX model matching the stored id, falling back to the platform default.
    var mlxModelChoice: MLXModelChoice {
        MLXModelChoice.presets.first(where: { $0.id == mlxModelID }) ?? MLXModelChoice.platformDefault
    }
}
