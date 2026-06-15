//
//  InferenceModels.swift
//  AI Interconnect
//
//  Value types describing the local on-device inference backends and their
//  availability. Kept free of any backend-framework imports so it compiles
//  everywhere regardless of which engines are linked.
//

import Foundation

/// The inference backends the app can route a chat to.
enum InferenceBackend: String, CaseIterable, Identifiable, Codable, Sendable {
    /// Apple's built-in on-device model (Apple Intelligence). Zero download.
    case foundationModels
    /// MLX Swift — a downloaded 4-bit model running on the Apple-silicon GPU.
    case mlx
    /// A bundled Core ML model (embeddings / classifier helper).
    case coreML
    /// Any OpenAI-compatible or Anthropic endpoint (Ollama, LM Studio, Claude API, OpenAI).
    case remote

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .foundationModels: return "Apple Intelligence"
        case .mlx: return "MLX (on-device)"
        case .coreML: return "Core ML"
        case .remote: return "Remote LLM"
        }
    }

    var systemImage: String {
        switch self {
        case .foundationModels: return "apple.logo"
        case .mlx: return "cpu"
        case .coreML: return "square.stack.3d.up"
        case .remote: return "network"
        }
    }

    var aiosCompatibility: String {
        switch self {
        case .foundationModels, .mlx: return "mlx"
        case .coreML: return "cpu"
        case .remote: return "cloud_optional"
        }
    }
}

/// Wire format used when talking to a remote LLM endpoint.
enum RemoteAPIFormat: String, CaseIterable, Identifiable, Codable, Sendable {
    /// OpenAI chat-completions API — compatible with Ollama, LM Studio, OpenAI, Codex.
    case openAI = "openai"
    /// Anthropic Messages API — used by Claude Desktop / direct Claude API.
    case anthropic = "anthropic"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openAI: return "OpenAI-compatible"
        case .anthropic: return "Anthropic (Claude)"
        }
    }

    var hint: String {
        switch self {
        case .openAI: return "Ollama · LM Studio · OpenAI · Codex"
        case .anthropic: return "Claude API — requires an Anthropic API key"
        }
    }
}

/// Whether a backend can be used right now on this hardware/OS configuration.
enum BackendAvailability: Equatable, Sendable {
    /// Ready to generate immediately.
    case available
    /// Backend is supported but its model has not been downloaded yet.
    case requiresDownload
    /// Backend cannot run here; `reason` is shown to the user.
    case unavailable(reason: String)

    /// True only when generation can start without further setup.
    var isReady: Bool { self == .available }

    /// True when the backend exists on this device but needs a one-time download.
    var needsDownload: Bool { self == .requiresDownload }

    var reason: String? {
        if case let .unavailable(reason) = self { return reason }
        return nil
    }
}

/// Lightweight description of the model a backend will run.
struct ModelInfo: Identifiable, Sendable, Hashable {
    /// Stable identifier — e.g. a Hugging Face repo id or `"system"`.
    let id: String
    let displayName: String
    let backend: InferenceBackend
    /// Approximate on-disk size in megabytes, when known (download backends).
    let approxSizeMB: Int?
    /// Whether the model weights are present locally.
    var isDownloaded: Bool

    init(id: String, displayName: String, backend: InferenceBackend, approxSizeMB: Int? = nil, isDownloaded: Bool = true) {
        self.id = id
        self.displayName = displayName
        self.backend = backend
        self.approxSizeMB = approxSizeMB
        self.isDownloaded = isDownloaded
    }
}
