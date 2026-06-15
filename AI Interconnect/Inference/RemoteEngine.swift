//
//  RemoteEngine.swift
//  AI Interconnect
//
//  Streams responses from any OpenAI-compatible or Anthropic endpoint over the
//  local network (or internet). Covers:
//    • Ollama running on the Mac  →  http://mac-ip:11434/v1
//    • LM Studio running on Mac   →  http://mac-ip:1234/v1
//    • OpenAI / Codex             →  https://api.openai.com/v1
//    • Anthropic / Claude         →  https://api.anthropic.com/v1
//

import Foundation

/// Configuration snapshot passed to RemoteEngine at construction time.
struct RemoteEngineConfig: Equatable, Sendable {
    let baseURL: String
    let apiKey: String
    let modelName: String
    let format: RemoteAPIFormat
}

final class RemoteEngine: InferenceEngine {
    let backend: InferenceBackend = .remote

    var modelInfo: ModelInfo {
        let name = config.modelName.isEmpty ? "Remote LLM" : config.modelName
        return ModelInfo(id: name, displayName: name, backend: .remote)
    }

    private let config: RemoteEngineConfig
    private var currentTask: Task<Void, Never>?

    init(config: RemoteEngineConfig) {
        self.config = config
    }

    func availability() async -> BackendAvailability {
        let trimmed = config.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let url = URL(string: trimmed),
              url.scheme != nil,
              url.host != nil else {
            return .unavailable(reason: "Set a Remote LLM URL in Settings to use this backend.")
        }
        if config.modelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .unavailable(reason: "Set a model name in Settings → Remote LLM.")
        }
        return .available
    }

    func prepare(progress: @escaping @Sendable (Double) -> Void) async throws {
        let av = await availability()
        if case let .unavailable(reason) = av {
            throw InferenceError.backendUnavailable(reason: reason)
        }
        progress(1.0)
    }

    func generate(messages: [ChatMessage]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task { [weak self] in
                guard let self else { continuation.finish(); return }
                do {
                    let request = try self.buildRequest(messages: messages)
                    let (asyncBytes, response) = try await URLSession.shared.bytes(for: request)
                    if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
                        continuation.finish(throwing: InferenceError.underlying("HTTP \(http.statusCode) from remote endpoint."))
                        return
                    }
                    var lastEvent = ""
                    for try await line in asyncBytes.lines {
                        if Task.isCancelled { throw InferenceError.cancelled }
                        if line.hasPrefix("event:") {
                            lastEvent = String(line.dropFirst(6)).trimmingCharacters(in: .whitespaces)
                            continue
                        }
                        guard line.hasPrefix("data:") else { continue }
                        let payload = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                        if payload == "[DONE]" { break }
                        if let delta = self.extractDelta(from: payload, lastEvent: lastEvent), !delta.isEmpty {
                            continuation.yield(delta)
                        }
                    }
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish(throwing: InferenceError.cancelled)
                } catch let e as InferenceError {
                    continuation.finish(throwing: e)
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

    // MARK: - Request building

    private func buildRequest(messages: [ChatMessage]) throws -> URLRequest {
        let trimmed = config.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let baseURL = URL(string: trimmed), baseURL.scheme != nil else {
            throw InferenceError.backendUnavailable(reason: "Invalid remote URL.")
        }
        switch config.format {
        case .openAI:
            return try buildOpenAIRequest(baseURL: baseURL, messages: messages)
        case .anthropic:
            return try buildAnthropicRequest(baseURL: baseURL, messages: messages)
        }
    }

    private func buildOpenAIRequest(baseURL: URL, messages: [ChatMessage]) throws -> URLRequest {
        let url = baseURL.appendingPathComponent("chat/completions")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !config.apiKey.isEmpty {
            req.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")
        }
        let body: [String: Any] = [
            "model": config.modelName,
            "stream": true,
            "messages": messages.map { ["role": $0.role.rawValue, "content": $0.text] },
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        return req
    }

    private func buildAnthropicRequest(baseURL: URL, messages: [ChatMessage]) throws -> URLRequest {
        let url = baseURL.appendingPathComponent("messages")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(config.apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")

        let systemText = messages.first(where: { $0.role == .system })?.text ?? ""
        let turns = messages
            .filter { $0.role != .system }
            .map { ["role": $0.role.rawValue, "content": $0.text] }

        var body: [String: Any] = [
            "model": config.modelName,
            "max_tokens": 8096,
            "stream": true,
            "messages": turns,
        ]
        if !systemText.isEmpty { body["system"] = systemText }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        return req
    }

    // MARK: - SSE delta extraction

    private func extractDelta(from json: String, lastEvent: String) -> String? {
        guard let data = json.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        switch config.format {
        case .openAI:
            guard let choices = obj["choices"] as? [[String: Any]],
                  let delta = choices.first?["delta"] as? [String: Any],
                  let content = delta["content"] as? String else { return nil }
            return content
        case .anthropic:
            guard lastEvent == "content_block_delta",
                  let delta = obj["delta"] as? [String: Any],
                  delta["type"] as? String == "text_delta",
                  let text = delta["text"] as? String else { return nil }
            return text
        }
    }
}
