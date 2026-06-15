//
//  ChatStore.swift
//  AI Interconnect
//
//  Drives the Chat tab: holds the conversation, resolves which backend to use via
//  the coordinator, and streams deltas into the in-flight assistant message.
//

import Foundation
import Observation

@MainActor
@Observable
final class ChatStore {
    var conversation: Conversation
    var input: String = ""

    private(set) var isGenerating = false
    private(set) var lastError: String?
    /// The backend that actually served the most recent reply (may differ from the
    /// user's selection when fallback kicked in).
    private(set) var resolvedBackend: InferenceBackend?

    private let coordinator: InferenceCoordinator
    private var generationTask: Task<Void, Never>?
    private var currentEngine: (any InferenceEngine)?

    init(coordinator: InferenceCoordinator, systemPrompt: String) {
        self.coordinator = coordinator
        self.conversation = Conversation(systemPrompt: systemPrompt)
    }

    func updateSystemPrompt(_ prompt: String) {
        conversation.systemPrompt = prompt
    }

    func clear() {
        stop()
        conversation = Conversation(systemPrompt: conversation.systemPrompt)
        lastError = nil
        resolvedBackend = nil
    }

    func send() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isGenerating else { return }
        input = ""
        lastError = nil
        conversation.messages.append(ChatMessage(role: .user, text: text))
        let assistantID = UUID()
        conversation.messages.append(ChatMessage(id: assistantID, role: .assistant, isStreaming: true))
        isGenerating = true
        let prompt = conversation.promptMessages
        generationTask = Task { [weak self] in
            await self?.run(prompt: prompt, assistantID: assistantID)
        }
    }

    func stop() {
        generationTask?.cancel()
        currentEngine?.cancel()
        generationTask = nil
        currentEngine = nil
        if let index = streamingIndex() {
            conversation.messages[index].isStreaming = false
        }
        isGenerating = false
    }

    private func run(prompt: [ChatMessage], assistantID: UUID) async {
        defer {
            isGenerating = false
            currentEngine = nil
            generationTask = nil
        }

        guard let resolved = await coordinator.resolveEngine() else {
            finish(assistantID, error: "No inference backend is registered.")
            return
        }
        resolvedBackend = resolved.backend
        if let reason = resolved.availability.reason {
            finish(assistantID, error: reason)
            return
        }
        if let index = index(of: assistantID) {
            conversation.messages[index].backend = resolved.backend
        }

        // First-run download/load with progress, if needed.
        if resolved.availability.needsDownload {
            do {
                try await coordinator.prepare(resolved.backend)
            } catch {
                finish(assistantID, error: errorText(error))
                return
            }
        }

        currentEngine = resolved.engine
        do {
            let stream = resolved.engine.generate(messages: prompt)
            for try await delta in stream {
                if Task.isCancelled { break }
                guard let index = index(of: assistantID) else { break }
                conversation.messages[index].text += delta
            }
            if let index = index(of: assistantID) {
                conversation.messages[index].isStreaming = false
            }
        } catch is CancellationError {
            if let index = index(of: assistantID) { conversation.messages[index].isStreaming = false }
        } catch {
            finish(assistantID, error: errorText(error))
        }
    }

    private func finish(_ assistantID: UUID, error: String) {
        lastError = error
        if let index = index(of: assistantID) {
            conversation.messages[index].isStreaming = false
            if conversation.messages[index].text.isEmpty {
                conversation.messages[index].errorText = error
            } else {
                conversation.messages[index].errorText = error
            }
        }
    }

    private func errorText(_ error: Error) -> String {
        (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }

    private func index(of id: UUID) -> Int? {
        conversation.messages.firstIndex(where: { $0.id == id })
    }

    private func streamingIndex() -> Int? {
        conversation.messages.firstIndex(where: { $0.isStreaming })
    }
}
