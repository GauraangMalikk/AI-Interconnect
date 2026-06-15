//
//  InferenceEngine.swift
//  AI Interconnect
//
//  The single abstraction every local backend conforms to. Both MLX's ChatSession
//  and Apple's LanguageModelSession map onto this cleanly. The streaming contract is
//  deltas: each yielded String is the *new* text since the previous yield. The MLX
//  adapter yields deltas natively; the Foundation Models adapter diffs cumulative
//  snapshots down to deltas before yielding.
//

import Foundation

protocol InferenceEngine: AnyObject, Sendable {
    /// Which backend this engine implements.
    var backend: InferenceBackend { get }

    /// The model this engine will run. May change as the user picks a different
    /// model in Settings (engines are recreated when that happens).
    var modelInfo: ModelInfo { get }

    /// Whether the engine can generate right now. Re-checked at send time because
    /// some backends (Apple Intelligence) can become unavailable at runtime.
    func availability() async -> BackendAvailability

    /// Perform any one-time setup (e.g. download + load weights). Reports 0...1
    /// progress. No-op for backends that need nothing.
    func prepare(progress: @escaping @Sendable (Double) -> Void) async throws

    /// Stream a reply for the given conversation history. Yields text **deltas**.
    /// Terminates the stream by finishing; throws into the stream on failure.
    func generate(messages: [ChatMessage]) -> AsyncThrowingStream<String, Error>

    /// Cancel any in-flight generation.
    func cancel()
}

/// Errors surfaced by inference engines.
enum InferenceError: LocalizedError {
    case backendUnavailable(reason: String)
    case notPrepared
    case cancelled
    case underlying(String)

    var errorDescription: String? {
        switch self {
        case let .backendUnavailable(reason): return reason
        case .notPrepared: return "The model is not loaded yet."
        case .cancelled: return "Generation was cancelled."
        case let .underlying(message): return message
        }
    }
}
