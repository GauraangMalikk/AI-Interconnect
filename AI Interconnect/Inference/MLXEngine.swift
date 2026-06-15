//
//  MLXEngine.swift
//  AI Interconnect
//
//  MLX Swift backend — a downloaded 4-bit LLM running on the Apple-silicon GPU.
//
//  This file compiles in two modes:
//   • Before the MLX Swift package is added (canImport(MLXLLM) == false): a stub
//     that reports the backend as unavailable, so the app builds and runs with the
//     other backends.
//   • After the package is added: the real engine using LLMModelFactory + ChatSession.
//
//  MLX needs a real Metal GPU, so it is gated off the iOS Simulator and non-arm64.
//

import Foundation

#if canImport(MLXLLM) && canImport(MLXLMCommon) && canImport(MLX)
import MLX
import MLXLLM
import MLXLMCommon

final class MLXEngine: InferenceEngine {
    let backend: InferenceBackend = .mlx
    private(set) var modelInfo: ModelInfo

    private let modelId: String
    private let cacheLimitBytes: Int
    private var container: ModelContainer?
    private var isPrepared = false
    private var currentTask: Task<Void, Never>?

    init(modelId: String, displayName: String, approxSizeMB: Int?, cacheLimitBytes: Int) {
        self.modelId = modelId
        self.cacheLimitBytes = cacheLimitBytes
        self.modelInfo = ModelInfo(
            id: modelId,
            displayName: displayName,
            backend: .mlx,
            approxSizeMB: approxSizeMB,
            isDownloaded: false
        )
    }

    func availability() async -> BackendAvailability {
        #if targetEnvironment(simulator)
        return .unavailable(reason: "MLX needs a physical Apple-silicon GPU — not available in the Simulator.")
        #elseif !arch(arm64)
        return .unavailable(reason: "MLX requires Apple silicon (arm64).")
        #else
        return isPrepared ? .available : .requiresDownload
        #endif
    }

    func prepare(progress: @escaping @Sendable (Double) -> Void) async throws {
        #if targetEnvironment(simulator) || !arch(arm64)
        throw InferenceError.backendUnavailable(reason: "MLX is unavailable on this device.")
        #else
        if container != nil { isPrepared = true; progress(1.0); return }
        MLX.Memory.cacheLimit = cacheLimitBytes
        let configuration = ModelConfiguration(id: modelId)
        let loaded = try await LLMModelFactory.shared.loadContainer(configuration: configuration) { p in
            progress(p.fractionCompleted)
        }
        container = loaded
        isPrepared = true
        modelInfo.isDownloaded = true
        progress(1.0)
        #endif
    }

    func generate(messages: [ChatMessage]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task { [weak self] in
                guard let self else { continuation.finish(); return }
                do {
                    if self.container == nil {
                        try await self.prepare(progress: { _ in })
                    }
                    guard let container = self.container else {
                        continuation.finish(throwing: InferenceError.notPrepared)
                        return
                    }
                    let (instructions, prompt) = Self.flatten(messages)
                    let session = ChatSession(container, instructions: instructions)
                    for try await chunk in session.streamResponse(to: prompt) {
                        if Task.isCancelled {
                            continuation.finish(throwing: InferenceError.cancelled)
                            return
                        }
                        continuation.yield(chunk)
                    }
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish(throwing: InferenceError.cancelled)
                } catch {
                    continuation.finish(throwing: InferenceError.underlying(error.localizedDescription))
                }
            }
            self.currentTask = task
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func cancel() {
        currentTask?.cancel()
        currentTask = nil
    }

    /// Collapse a conversation into (instructions, prompt) for ChatSession.
    private static func flatten(_ messages: [ChatMessage]) -> (String, String) {
        let instructions = messages.first(where: { $0.role == .system })?.text
            ?? Conversation.defaultSystemPrompt
        let turns = messages.filter { $0.role != .system }
        if turns.count <= 1 {
            return (instructions, turns.last?.text ?? "")
        }
        var prompt = ""
        for message in turns {
            switch message.role {
            case .user: prompt += "User: \(message.text)\n"
            case .assistant: prompt += "Assistant: \(message.text)\n"
            case .system: break
            }
        }
        prompt += "Assistant:"
        return (instructions, prompt)
    }
}

#else

/// Stub used until the MLX Swift package is linked. Reports unavailable so the
/// coordinator falls back to another backend.
final class MLXEngine: InferenceEngine {
    let backend: InferenceBackend = .mlx
    let modelInfo: ModelInfo

    init(modelId: String, displayName: String, approxSizeMB: Int?, cacheLimitBytes: Int) {
        self.modelInfo = ModelInfo(
            id: modelId, displayName: displayName, backend: .mlx,
            approxSizeMB: approxSizeMB, isDownloaded: false)
    }

    func availability() async -> BackendAvailability {
        .unavailable(reason: "Add the MLX Swift package to enable on-device MLX inference.")
    }
    func prepare(progress: @escaping @Sendable (Double) -> Void) async throws {
        throw InferenceError.backendUnavailable(reason: "MLX Swift package not linked.")
    }
    func generate(messages: [ChatMessage]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { $0.finish(throwing: InferenceError.backendUnavailable(reason: "MLX Swift package not linked.")) }
    }
    func cancel() {}
}

#endif
