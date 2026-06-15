//
//  CoreMLEngine.swift
//  AI Interconnect
//
//  Core ML backend. Honest framing: Core ML has no turnkey autoregressive
//  text-generation runtime (you must hand-roll the token loop, sampling, and
//  KV-cache). So this backend is positioned as an optional embeddings/classifier
//  helper. For chat it reports `.unavailable`, which keeps the coordinator from
//  ever routing a conversation here while still letting the backend appear in the
//  UI as an available *capability* of the node.
//

import Foundation
import CoreML

final class CoreMLEngine: InferenceEngine {
    let backend: InferenceBackend = .coreML

    /// Name (without extension) of a compiled `.mlmodelc` bundled in the app, if any.
    private let bundledModelName: String?

    let modelInfo: ModelInfo

    init(bundledModelName: String? = nil) {
        self.bundledModelName = bundledModelName
        self.modelInfo = ModelInfo(
            id: bundledModelName ?? "coreml-none",
            displayName: bundledModelName ?? "Core ML (no model bundled)",
            backend: .coreML,
            approxSizeMB: nil,
            isDownloaded: bundledModelName != nil
        )
    }

    /// Whether a compiled model is present in the bundle.
    private var bundledModelURL: URL? {
        guard let bundledModelName else { return nil }
        return Bundle.main.url(forResource: bundledModelName, withExtension: "mlmodelc")
    }

    func availability() async -> BackendAvailability {
        // Chat is intentionally not supported on Core ML in v1.
        if bundledModelURL == nil {
            return .unavailable(reason: "No Core ML model bundled. Core ML is reserved for embeddings/classification.")
        }
        return .unavailable(reason: "Core ML is configured for embeddings/classification, not chat. Use MLX or Apple Intelligence.")
    }

    func prepare(progress: @escaping @Sendable (Double) -> Void) async throws {
        throw InferenceError.backendUnavailable(reason: "Core ML chat is not supported in this build.")
    }

    func generate(messages: [ChatMessage]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream {
            $0.finish(throwing: InferenceError.backendUnavailable(
                reason: "Core ML chat is not supported. Use MLX or Apple Intelligence."))
        }
    }

    func cancel() {}

    // MARK: - Embeddings / classification entry point (future use)

    /// Loads the bundled compiled model, if present. Generation-free helper that a
    /// future RAG/classification feature can call directly (not part of the chat path).
    func loadModel() throws -> MLModel {
        guard let url = bundledModelURL else {
            throw InferenceError.backendUnavailable(reason: "No Core ML model bundled.")
        }
        return try MLModel(contentsOf: url)
    }
}
