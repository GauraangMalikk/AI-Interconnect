//
//  ChatModels.swift
//  AI Interconnect
//
//  In-memory chat domain types. v1 keeps conversation state in memory inside the
//  @Observable stores (no SwiftData); persistence is a later enhancement.
//

import Foundation

enum ChatRole: String, Codable, Sendable, Hashable {
    case system
    case user
    case assistant
}

/// A single turn in a conversation. `isStreaming` is set on the assistant message
/// that is currently being filled in token-by-token.
struct ChatMessage: Identifiable, Hashable, Sendable {
    let id: UUID
    var role: ChatRole
    var text: String
    var isStreaming: Bool
    /// Which backend produced an assistant message (nil for user/system).
    var backend: InferenceBackend?
    /// Populated when generation fails, so the UI can show an inline error.
    var errorText: String?

    init(
        id: UUID = UUID(),
        role: ChatRole,
        text: String = "",
        isStreaming: Bool = false,
        backend: InferenceBackend? = nil,
        errorText: String? = nil
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.isStreaming = isStreaming
        self.backend = backend
        self.errorText = errorText
    }
}

/// An ordered conversation. The system prompt is stored separately so it can be
/// reapplied when the active backend changes mid-conversation.
struct Conversation: Identifiable, Sendable {
    let id: UUID
    var title: String
    var systemPrompt: String
    var messages: [ChatMessage]

    init(
        id: UUID = UUID(),
        title: String = "New Chat",
        systemPrompt: String = Conversation.defaultSystemPrompt,
        messages: [ChatMessage] = []
    ) {
        self.id = id
        self.title = title
        self.systemPrompt = systemPrompt
        self.messages = messages
    }

    static let defaultSystemPrompt =
        "You are AI Interconnect, a private on-device assistant running locally on Apple hardware. Be concise and helpful."

    /// Messages to feed an engine: the system prompt prepended to the turn history,
    /// excluding any in-flight streaming placeholder.
    var promptMessages: [ChatMessage] {
        var out: [ChatMessage] = []
        if !systemPrompt.isEmpty {
            out.append(ChatMessage(role: .system, text: systemPrompt))
        }
        out.append(contentsOf: messages.filter { !$0.isStreaming })
        return out
    }
}
