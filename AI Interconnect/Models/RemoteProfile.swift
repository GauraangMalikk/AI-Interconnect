//
//  RemoteProfile.swift
//  AI Interconnect
//
//  One named remote-LLM endpoint. Multiple profiles let the user configure
//  Ollama, LM Studio, Claude, and OpenAI once and switch with a tap.
//

import Foundation

struct RemoteProfile: Identifiable, Codable, Sendable, Equatable, Hashable {
    var id: UUID
    var name: String
    var baseURL: String
    var modelName: String
    var apiKey: String
    var format: RemoteAPIFormat

    init(
        id: UUID = UUID(),
        name: String,
        baseURL: String,
        modelName: String,
        apiKey: String = "",
        format: RemoteAPIFormat
    ) {
        self.id = id
        self.name = name
        self.baseURL = baseURL
        self.modelName = modelName
        self.apiKey = apiKey
        self.format = format
    }

    var engineConfig: RemoteEngineConfig {
        RemoteEngineConfig(baseURL: baseURL, apiKey: apiKey, modelName: modelName, format: format)
    }

    /// Pre-built profiles. `macIP` is the LAN address of the Mac running local servers.
    /// Do NOT hardcode a real address here — enter your Mac's IP in the app's Remote profile UI.
    static func defaultProfiles(macIP: String = "127.0.0.1") -> [RemoteProfile] {
        [
            RemoteProfile(
                name: "Ollama",
                baseURL: "http://\(macIP):11434/v1",
                modelName: "qwen3:8b",
                format: .openAI
            ),
            RemoteProfile(
                name: "LM Studio",
                baseURL: "http://\(macIP):1234/v1",
                modelName: "",
                format: .openAI
            ),
            RemoteProfile(
                name: "Claude API",
                baseURL: "https://api.anthropic.com/v1",
                modelName: "claude-opus-4-5",
                format: .anthropic
            ),
            RemoteProfile(
                name: "OpenAI / Codex",
                baseURL: "https://api.openai.com/v1",
                modelName: "gpt-4o",
                format: .openAI
            ),
        ]
    }
}
