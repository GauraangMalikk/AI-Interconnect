//
//  HubModels.swift
//  AI Interconnect
//
//  Codable mirrors of the AIOS hub HTTP contract (verified against
//  aios_hub/server.py, router.py, actions.py). Decoders use decodeIfPresent with
//  defaults so a hub that omits optional fields still parses cleanly. JSON keys are
//  snake_case and mapped explicitly (no global key strategy) so free-form JSONValue
//  blocks keep their original keys for display.
//
//  All init(from:) and encode(to:) methods are marked `nonisolated` so they can be
//  called from AIOSClient (a non-@MainActor actor) without Swift 6 isolation warnings.
//

import Foundation

// MARK: - Free-form JSON

/// A decoded-but-untyped JSON value, used for hub fields whose shape is open
/// (`params`, action `data`, and the topology `home_os`/`building_os`/`internet_ai`).
enum JSONValue: Codable, Hashable, Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else if let value = try? container.decode([String: JSONValue].self) {
            self = .object(value)
        } else {
            self = .null
        }
    }

    nonisolated func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }

    var asString: String? {
        switch self {
        case .string(let value): return value
        case .number(let value): return value == value.rounded() ? String(Int(value)) : String(value)
        case .bool(let value): return String(value)
        default: return nil
        }
    }

    var asObject: [String: JSONValue]? {
        if case .object(let value) = self { return value }
        return nil
    }

    var asArray: [JSONValue]? {
        if case .array(let value) = self { return value }
        return nil
    }

    /// Flatten to "key: value" lines for a simple read-only display.
    func displayLines(indent: Int = 0) -> [String] {
        let pad = String(repeating: "  ", count: indent)
        switch self {
        case .object(let dict):
            return dict.sorted(by: { $0.key < $1.key }).flatMap { key, value -> [String] in
                if case .object = value {
                    return ["\(pad)\(key):"] + value.displayLines(indent: indent + 1)
                } else if case .array = value {
                    return ["\(pad)\(key):"] + value.displayLines(indent: indent + 1)
                } else {
                    return ["\(pad)\(key): \(value.asString ?? "")"]
                }
            }
        case .array(let array):
            return array.flatMap { $0.displayLines(indent: indent) }
        default:
            return [pad + (asString ?? "")]
        }
    }
}

// MARK: - /api/status

struct HubStatus: Codable, Sendable, Equatable {
    var ok: Bool
    var name: String
    var allowControl: Bool
    var dryRun: Bool
    var authRequired: Bool
    var issues: [String]

    enum CodingKeys: String, CodingKey {
        case ok, name, issues
        case allowControl = "allow_control"
        case dryRun = "dry_run"
        case authRequired = "auth_required"
    }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = try c.decodeIfPresent(Bool.self, forKey: .ok) ?? true
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "AIOS Hub"
        allowControl = try c.decodeIfPresent(Bool.self, forKey: .allowControl) ?? false
        dryRun = try c.decodeIfPresent(Bool.self, forKey: .dryRun) ?? true
        authRequired = try c.decodeIfPresent(Bool.self, forKey: .authRequired) ?? false
        issues = try c.decodeIfPresent([String].self, forKey: .issues) ?? []
    }
}

// MARK: - Devices

struct WakeOnLAN: Codable, Sendable, Hashable {
    var mac: String?
    var broadcast: String?
    var port: Int?

    enum CodingKeys: String, CodingKey { case mac, broadcast, port }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mac = try c.decodeIfPresent(String.self, forKey: .mac)
        broadcast = try c.decodeIfPresent(String.self, forKey: .broadcast)
        port = try c.decodeIfPresent(Int.self, forKey: .port)
    }
}

struct DeviceControl: Codable, Sendable, Hashable {
    var rdpURL: String?
    var vncURL: String?
    var spiceURL: String?
    var webURL: String?
    var sshUser: String?

    enum CodingKeys: String, CodingKey {
        case rdpURL = "rdp_url"
        case vncURL = "vnc_url"
        case spiceURL = "spice_url"
        case webURL = "web_url"
        case sshUser = "ssh_user"
    }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        rdpURL = try c.decodeIfPresent(String.self, forKey: .rdpURL)
        vncURL = try c.decodeIfPresent(String.self, forKey: .vncURL)
        spiceURL = try c.decodeIfPresent(String.self, forKey: .spiceURL)
        webURL = try c.decodeIfPresent(String.self, forKey: .webURL)
        sshUser = try c.decodeIfPresent(String.self, forKey: .sshUser)
    }

    /// Remote-control URLs present on this device, labeled.
    var urls: [(label: String, value: String)] {
        var out: [(String, String)] = []
        if let v = vncURL { out.append(("VNC", v)) }
        if let v = rdpURL { out.append(("RDP", v)) }
        if let v = spiceURL { out.append(("SPICE", v)) }
        if let v = webURL { out.append(("Web", v)) }
        return out
    }
}

struct Device: Codable, Sendable, Identifiable, Hashable {
    var id: String
    var name: String
    var type: String
    var aliases: [String]
    var host: String?
    var capabilities: [String]
    var wakeOnLAN: WakeOnLAN?
    var control: DeviceControl?

    enum CodingKeys: String, CodingKey {
        case id, name, type, aliases, host, capabilities, control
        case wakeOnLAN = "wake_on_lan"
    }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? id
        type = try c.decodeIfPresent(String.self, forKey: .type) ?? "device"
        aliases = try c.decodeIfPresent([String].self, forKey: .aliases) ?? []
        host = try c.decodeIfPresent(String.self, forKey: .host)
        capabilities = try c.decodeIfPresent([String].self, forKey: .capabilities) ?? []
        wakeOnLAN = try c.decodeIfPresent(WakeOnLAN.self, forKey: .wakeOnLAN)
        control = try c.decodeIfPresent(DeviceControl.self, forKey: .control)
    }

    var hasScreen: Bool { !(control?.urls.isEmpty ?? true) }
}

struct DevicesResponse: Codable, Sendable {
    var devices: [Device]

    enum CodingKeys: String, CodingKey { case devices }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        devices = try c.decodeIfPresent([Device].self, forKey: .devices) ?? []
    }
}

// MARK: - Scenes

struct SceneStep: Codable, Sendable, Hashable {
    var device: String?
    var action: String
    var params: JSONValue?

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        device = try c.decodeIfPresent(String.self, forKey: .device)
        action = try c.decodeIfPresent(String.self, forKey: .action) ?? ""
        params = try c.decodeIfPresent(JSONValue.self, forKey: .params)
    }

    enum CodingKeys: String, CodingKey { case device, action, params }
}

struct HubScene: Codable, Sendable, Identifiable, Hashable {
    var id: String
    var name: String
    var triggers: [String]
    var steps: [SceneStep]

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? id
        triggers = try c.decodeIfPresent([String].self, forKey: .triggers) ?? []
        steps = try c.decodeIfPresent([SceneStep].self, forKey: .steps) ?? []
    }

    enum CodingKeys: String, CodingKey { case id, name, triggers, steps }
}

struct ScenesResponse: Codable, Sendable {
    var scenes: [HubScene]

    enum CodingKeys: String, CodingKey { case scenes }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        scenes = try c.decodeIfPresent([HubScene].self, forKey: .scenes) ?? []
    }
}

// MARK: - Screens

struct Screen: Codable, Sendable, Identifiable, Hashable {
    var id: String
    var name: String
    var type: String
    var control: DeviceControl?

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? id
        type = try c.decodeIfPresent(String.self, forKey: .type) ?? "device"
        control = try c.decodeIfPresent(DeviceControl.self, forKey: .control)
    }

    enum CodingKeys: String, CodingKey { case id, name, type, control }
}

struct ScreensResponse: Codable, Sendable {
    var screens: [Screen]

    enum CodingKeys: String, CodingKey { case screens }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        screens = try c.decodeIfPresent([Screen].self, forKey: .screens) ?? []
    }
}

// MARK: - Harnesses

struct Harness: Codable, Sendable, Identifiable, Hashable {
    var id: String
    var name: String
    var role: String
    var defaultModels: [String]
    var privacyBoundary: String?

    enum CodingKeys: String, CodingKey {
        case id, name, role
        case defaultModels = "default_models"
        case privacyBoundary = "privacy_boundary"
    }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? id
        role = try c.decodeIfPresent(String.self, forKey: .role) ?? ""
        defaultModels = try c.decodeIfPresent([String].self, forKey: .defaultModels) ?? []
        privacyBoundary = try c.decodeIfPresent(String.self, forKey: .privacyBoundary)
    }
}

struct HarnessesResponse: Codable, Sendable {
    var harnesses: [Harness]

    enum CodingKeys: String, CodingKey { case harnesses }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        harnesses = try c.decodeIfPresent([Harness].self, forKey: .harnesses) ?? []
    }
}

// MARK: - Topology

struct LocalLLMConfig: Codable, Sendable, Hashable {
    var enabled: Bool
    var provider: String?
    var baseURL: String?
    var model: String?

    enum CodingKeys: String, CodingKey {
        case enabled, provider, model
        case baseURL = "base_url"
    }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
        provider = try c.decodeIfPresent(String.self, forKey: .provider)
        baseURL = try c.decodeIfPresent(String.self, forKey: .baseURL)
        model = try c.decodeIfPresent(String.self, forKey: .model)
    }
}

struct SpeechToTextConfig: Codable, Sendable, Hashable {
    var enabled: Bool
    var provider: String?
    var command: String?

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
        provider = try c.decodeIfPresent(String.self, forKey: .provider)
        command = try c.decodeIfPresent(String.self, forKey: .command)
    }

    enum CodingKeys: String, CodingKey { case enabled, provider, command }
}

struct LocalAIConfig: Codable, Sendable {
    var llm: LocalLLMConfig?
    var speechToText: SpeechToTextConfig?

    enum CodingKeys: String, CodingKey {
        case llm
        case speechToText = "speech_to_text"
    }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        llm = try c.decodeIfPresent(LocalLLMConfig.self, forKey: .llm)
        speechToText = try c.decodeIfPresent(SpeechToTextConfig.self, forKey: .speechToText)
    }
}

struct Topology: Codable, Sendable {
    var homeOS: JSONValue?
    var buildingOS: JSONValue?
    var internetAI: JSONValue?
    var harnesses: [Harness]
    var localAI: LocalAIConfig?

    enum CodingKeys: String, CodingKey {
        case homeOS = "home_os"
        case buildingOS = "building_os"
        case internetAI = "internet_ai"
        case harnesses
        case localAI = "local_ai"
    }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        homeOS = try c.decodeIfPresent(JSONValue.self, forKey: .homeOS)
        buildingOS = try c.decodeIfPresent(JSONValue.self, forKey: .buildingOS)
        internetAI = try c.decodeIfPresent(JSONValue.self, forKey: .internetAI)
        harnesses = try c.decodeIfPresent([Harness].self, forKey: .harnesses) ?? []
        localAI = try c.decodeIfPresent(LocalAIConfig.self, forKey: .localAI)
    }
}

// MARK: - Action results

struct ActionResult: Codable, Sendable, Identifiable, Hashable {
    let uuid = UUID()
    var ok: Bool
    var action: String?
    var device: String?
    var dryRun: Bool
    var message: String?
    var command: [String]?
    var data: JSONValue?
    var error: String?

    var id: UUID { uuid }

    enum CodingKeys: String, CodingKey {
        case ok, action, device, message, command, data, error
        case dryRun = "dry_run"
    }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = try c.decodeIfPresent(Bool.self, forKey: .ok) ?? false
        action = try c.decodeIfPresent(String.self, forKey: .action)
        device = try c.decodeIfPresent(String.self, forKey: .device)
        dryRun = try c.decodeIfPresent(Bool.self, forKey: .dryRun) ?? false
        message = try c.decodeIfPresent(String.self, forKey: .message)
        command = try c.decodeIfPresent([String].self, forKey: .command)
        data = try c.decodeIfPresent(JSONValue.self, forKey: .data)
        error = try c.decodeIfPresent(String.self, forKey: .error)
    }
}

// MARK: - Command

enum CommandMode: String, Sendable {
    case scene, action, screen, screens, wake, brightness, localAI = "local_ai", unmatched, unknown

    init(raw: String?) {
        self = CommandMode(rawValue: raw ?? "") ?? .unknown
    }

    var label: String {
        switch self {
        case .localAI: return "local AI"
        default: return rawValue
        }
    }
}

struct CommandResponse: Codable, Sendable {
    var ok: Bool
    var modeRaw: String?
    var input: String?
    var result: JSONValue?
    var error: String?

    var mode: CommandMode { CommandMode(raw: modeRaw) }

    enum CodingKeys: String, CodingKey {
        case ok, input, result, error
        case modeRaw = "mode"
    }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = try c.decodeIfPresent(Bool.self, forKey: .ok) ?? false
        modeRaw = try c.decodeIfPresent(String.self, forKey: .modeRaw)
        input = try c.decodeIfPresent(String.self, forKey: .input)
        result = try c.decodeIfPresent(JSONValue.self, forKey: .result)
        error = try c.decodeIfPresent(String.self, forKey: .error)
    }
}

struct SceneRunResponse: Codable, Sendable {
    var scene: String
    var results: [ActionResult]

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        scene = try c.decodeIfPresent(String.self, forKey: .scene) ?? ""
        results = try c.decodeIfPresent([ActionResult].self, forKey: .results) ?? []
    }

    enum CodingKeys: String, CodingKey { case scene, results }
}

/// The `{ok:false, error:...}` envelope returned on logical/HTTP errors.
struct ErrorEnvelope: Codable, Sendable {
    var ok: Bool?
    var error: String?

    enum CodingKeys: String, CodingKey { case ok, error }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = try c.decodeIfPresent(Bool.self, forKey: .ok)
        error = try c.decodeIfPresent(String.self, forKey: .error)
    }
}
