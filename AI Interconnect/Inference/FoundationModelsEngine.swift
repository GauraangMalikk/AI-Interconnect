//
//  FoundationModelsEngine.swift
//  AI Interconnect
//
//  Apple Foundation Models backend (Apple Intelligence on-device LLM, iOS/macOS 26).
//  No download. Availability is dynamic — Apple Intelligence can be off even on
//  eligible hardware — so we re-check at send time.
//

import Foundation

#if canImport(FoundationModels)
import FoundationModels

final class FoundationModelsEngine: InferenceEngine {
    let backend: InferenceBackend = .foundationModels
    let modelInfo = ModelInfo(
        id: "system",
        displayName: "Apple Intelligence (system model)",
        backend: .foundationModels,
        approxSizeMB: nil,
        isDownloaded: true
    )

    private var currentTask: Task<Void, Never>?

    func availability() async -> BackendAvailability {
        switch SystemLanguageModel.default.availability {
        case .available:
            return .available
        case .unavailable(let reason):
            switch reason {
            case .appleIntelligenceNotEnabled:
                return .unavailable(reason: "Turn on Apple Intelligence in Settings to use this backend.")
            case .modelNotReady:
                return .unavailable(reason: "The system model is still downloading — try again shortly.")
            case .deviceNotEligible:
                return .unavailable(reason: "This device isn't eligible for Apple Intelligence.")
            @unknown default:
                return .unavailable(reason: "Apple Intelligence is unavailable on this device.")
            }
        @unknown default:
            return .unavailable(reason: "Apple Intelligence availability is unknown.")
        }
    }

    func prepare(progress: @escaping @Sendable (Double) -> Void) async throws {
        // The system model needs no app-managed download. Surface availability as failure.
        let availability = await availability()
        if case let .unavailable(reason) = availability {
            throw InferenceError.backendUnavailable(reason: reason)
        }
        progress(1.0)
    }

    func generate(messages: [ChatMessage]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task { [weak self] in
                guard let self else { continuation.finish(); return }

                if case let .unavailable(reason) = await self.availability() {
                    continuation.finish(throwing: InferenceError.backendUnavailable(reason: reason))
                    return
                }

                let (instructions, prompt) = Self.flatten(messages)
                let session = LanguageModelSession(instructions: instructions)

                // Stream using cumulative snapshots; diff each against previous to emit deltas.
                var previous = ""
                do {
                    for try await snapshot in session.streamResponse(to: prompt) {
                        if Task.isCancelled {
                            continuation.finish(throwing: InferenceError.cancelled)
                            return
                        }
                        let delta = String(snapshot.content.dropFirst(previous.count))
                        if !delta.isEmpty {
                            continuation.yield(delta)
                        }
                        previous = snapshot.content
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

    /// Collapse a conversation into (instructions, prompt). The system message
    /// becomes the session instructions; the remaining turns are formatted into a
    /// single prompt so multi-turn context is preserved.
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

/// Fallback when the FoundationModels framework isn't available in the SDK.
final class FoundationModelsEngine: InferenceEngine {
    let backend: InferenceBackend = .foundationModels
    let modelInfo = ModelInfo(id: "system", displayName: "Apple Intelligence", backend: .foundationModels)

    func availability() async -> BackendAvailability {
        .unavailable(reason: "Foundation Models isn't available in this build.")
    }
    func prepare(progress: @escaping @Sendable (Double) -> Void) async throws {
        throw InferenceError.backendUnavailable(reason: "Foundation Models isn't available in this build.")
    }
    func generate(messages: [ChatMessage]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { $0.finish(throwing: InferenceError.backendUnavailable(reason: "Foundation Models isn't available in this build.")) }
    }
    func cancel() {}
}

#endif
