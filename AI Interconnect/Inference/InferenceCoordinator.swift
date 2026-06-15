//
//  InferenceCoordinator.swift
//  AI Interconnect
//
//  Owns the three engines, tracks their availability, and resolves which engine a
//  chat should use — honoring the user's selection but falling back to the next
//  available backend when the selected one can't run right now.
//

import Foundation
import Observation

/// A choice of MLX model to download/run.
struct MLXModelChoice: Equatable, Sendable {
    let id: String
    let displayName: String
    let approxSizeMB: Int

    /// Sensible per-platform default: a small model on iPhone, a larger one on Mac.
    static var platformDefault: MLXModelChoice {
        #if os(macOS)
        return MLXModelChoice(id: "mlx-community/Qwen3-4B-4bit",
                              displayName: "Qwen3 4B (4-bit)", approxSizeMB: 2300)
        #else
        return MLXModelChoice(id: "mlx-community/Llama-3.2-1B-Instruct-4bit",
                              displayName: "Llama 3.2 1B Instruct (4-bit)", approxSizeMB: 700)
        #endif
    }

    /// A few well-known options the user can pick in Settings.
    static let presets: [MLXModelChoice] = [
        MLXModelChoice(id: "mlx-community/Llama-3.2-1B-Instruct-4bit", displayName: "Llama 3.2 1B Instruct (4-bit)", approxSizeMB: 700),
        MLXModelChoice(id: "mlx-community/Llama-3.2-3B-Instruct-4bit", displayName: "Llama 3.2 3B Instruct (4-bit)", approxSizeMB: 1800),
        MLXModelChoice(id: "mlx-community/Qwen3-4B-4bit", displayName: "Qwen3 4B (4-bit)", approxSizeMB: 2300),
        MLXModelChoice(id: "mlx-community/Qwen2.5-1.5B-Instruct-4bit", displayName: "Qwen2.5 1.5B Instruct (4-bit)", approxSizeMB: 900),
    ]
}

@MainActor
@Observable
final class InferenceCoordinator {
    /// User-selected backend (persisted by SettingsStore).
    var selected: InferenceBackend {
        didSet { onSelectionChange?(selected) }
    }

    /// Latest known availability per backend (for the UI).
    private(set) var availability: [InferenceBackend: BackendAvailability] = [:]

    /// Non-nil while a backend is downloading/loading its model.
    private(set) var preparing: InferenceBackend?
    private(set) var prepareProgress: Double = 0

    /// Called when the user changes the selection (so SettingsStore can persist it).
    var onSelectionChange: ((InferenceBackend) -> Void)?

    private var engines: [InferenceBackend: any InferenceEngine] = [:]

    init(selected: InferenceBackend, mlxModel: MLXModelChoice, remoteConfig: RemoteEngineConfig) {
        self.selected = selected
        rebuildEngines(mlxModel: mlxModel, remoteConfig: remoteConfig)
    }

    /// (Re)create all engines — call when the MLX model choice changes.
    func rebuildEngines(mlxModel: MLXModelChoice, remoteConfig: RemoteEngineConfig) {
        let cacheLimit: Int
        #if os(macOS)
        cacheLimit = 512 * 1024 * 1024
        #else
        cacheLimit = 20 * 1024 * 1024
        #endif
        engines = [
            .foundationModels: FoundationModelsEngine(),
            .mlx: MLXEngine(
                modelId: mlxModel.id,
                displayName: mlxModel.displayName,
                approxSizeMB: mlxModel.approxSizeMB,
                cacheLimitBytes: cacheLimit
            ),
            .coreML: CoreMLEngine(),
            .remote: RemoteEngine(config: remoteConfig),
        ]
    }

    /// Cheaply swap only the remote engine (no MLX model is discarded).
    func updateRemoteEngine(config: RemoteEngineConfig) {
        engines[.remote] = RemoteEngine(config: config)
    }

    func engine(for backend: InferenceBackend) -> (any InferenceEngine)? {
        engines[backend]
    }

    func modelInfo(for backend: InferenceBackend) -> ModelInfo? {
        engines[backend]?.modelInfo
    }

    /// Refresh the availability map for all backends.
    func refreshAvailability() async {
        var result: [InferenceBackend: BackendAvailability] = [:]
        for backend in InferenceBackend.allCases {
            if let engine = engines[backend] {
                result[backend] = await engine.availability()
            }
        }
        availability = result
    }

    /// Backend preference order for fallback. iPhone prefers the zero-download
    /// system model first; Mac prefers MLX (larger models, native GPU).
    var preferenceOrder: [InferenceBackend] {
        #if os(macOS)
        return [.mlx, .foundationModels, .coreML]
        #else
        return [.foundationModels, .mlx, .coreML]
        #endif
    }

    /// Resolve the engine to use: the selected backend if it isn't `.unavailable`,
    /// else the first non-unavailable backend in preference order.
    func resolveEngine() async -> (engine: any InferenceEngine, backend: InferenceBackend, availability: BackendAvailability)? {
        guard let selectedEngine = engines[selected] else { return nil }
        let selectedAvailability = await selectedEngine.availability()
        if selectedAvailability.reason == nil {
            return (selectedEngine, selected, selectedAvailability)
        }
        for backend in preferenceOrder where backend != selected {
            guard let engine = engines[backend] else { continue }
            let availability = await engine.availability()
            if availability.reason == nil {
                return (engine, backend, availability)
            }
        }
        // Everything unavailable — return selected so the caller can show its reason.
        return (selectedEngine, selected, selectedAvailability)
    }

    /// Ensure the given backend's model is loaded, reporting progress to `prepareProgress`.
    func prepare(_ backend: InferenceBackend) async throws {
        guard let engine = engines[backend] else {
            throw InferenceError.backendUnavailable(reason: "Backend not registered.")
        }
        preparing = backend
        prepareProgress = 0
        defer { preparing = nil }
        try await engine.prepare(progress: { [weak self] value in
            Task { @MainActor [weak self] in self?.prepareProgress = value }
        })
        await refreshAvailability()
    }
}
