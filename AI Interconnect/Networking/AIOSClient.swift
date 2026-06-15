//
//  AIOSClient.swift
//  AI Interconnect
//
//  Async URLSession client for the AIOS hub. An `actor` so base URL + token are
//  mutated safely from the main actor while requests run concurrently.
//
//  Contract notes enforced here:
//   • Never set an `Origin` header (URLSession omits it; native clients are allowed).
//   • Bearer token on every request when set (harmless on GET, required on POST).
//   • 401/403/404/405/429 mapped to typed AIOSError; 200+{ok:false} left to decode.
//   • POSTs retry on 429 with exponential backoff (respecting the 60/min budget).
//   • 1 MB client-side body cap.
//

import Foundation

actor AIOSClient {
    private var baseURL: URL?
    private var token: String?
    private let session: URLSession
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    private static let maxBodyBytes = 1_000_000

    init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        configuration.waitsForConnectivity = false
        // Do NOT inject an Origin header — the hub allows requests without one.
        self.session = URLSession(configuration: configuration)
    }

    /// Update endpoint + credentials. Call whenever Settings change.
    func configure(baseURL: URL?, token: String?) {
        self.baseURL = baseURL
        self.token = (token?.isEmpty == false) ? token : nil
    }

    // MARK: - GET endpoints

    func status() async throws -> HubStatus {
        try await get("api/status", as: HubStatus.self)
    }

    func devices() async throws -> [Device] {
        try await get("api/devices", as: DevicesResponse.self).devices
    }

    func scenes() async throws -> [HubScene] {
        try await get("api/scenes", as: ScenesResponse.self).scenes
    }

    func screens() async throws -> [Screen] {
        try await get("api/screens", as: ScreensResponse.self).screens
    }

    func harnesses() async throws -> [Harness] {
        try await get("api/harnesses", as: HarnessesResponse.self).harnesses
    }

    func topology() async throws -> Topology {
        try await get("api/topology", as: Topology.self)
    }

    // MARK: - POST endpoints

    func command(text: String) async throws -> CommandResponse {
        let body: [String: JSONValue] = ["text": .string(text)]
        return try await post("api/command", body: body, as: CommandResponse.self)
    }

    func runAction(
        device: String,
        action: String,
        params: [String: JSONValue]? = nil,
        value: Int? = nil,
        target: String? = nil
    ) async throws -> ActionResult {
        var body: [String: JSONValue] = ["device": .string(device), "action": .string(action)]
        if let params { body["params"] = .object(params) }
        if let value { body["value"] = .number(Double(value)) }
        if let target { body["target"] = .string(target) }
        return try await post("api/action", body: body, as: ActionResult.self)
    }

    func setBrightness(device: String, value: Int) async throws -> ActionResult {
        let body: [String: JSONValue] = ["device": .string(device), "value": .number(Double(value))]
        return try await post("api/brightness", body: body, as: ActionResult.self)
    }

    func runScene(id: String) async throws -> SceneRunResponse {
        try await post("api/scenes/\(id)", body: [:], as: SceneRunResponse.self)
    }

    // MARK: - Core request machinery

    private func get<T: Decodable>(_ path: String, as type: T.Type) async throws -> T {
        let request = try makeRequest(path: path, method: "GET", body: nil)
        let data = try await send(request)
        return try decode(type, from: data)
    }

    private func post<T: Decodable>(_ path: String, body: [String: JSONValue], as type: T.Type) async throws -> T {
        let bodyData = try encodeBody(body)
        var attempt = 0
        while true {
            let request = try makeRequest(path: path, method: "POST", body: bodyData)
            do {
                let data = try await send(request)
                return try decode(type, from: data)
            } catch let error as AIOSError where error.isRetryable && attempt < 3 {
                attempt += 1
                let backoffNanos = UInt64(pow(2.0, Double(attempt))) * 1_000_000_000 // 2s,4s,8s
                try await Task.sleep(nanoseconds: backoffNanos)
            }
        }
    }

    private func encodeBody(_ body: [String: JSONValue]) throws -> Data {
        let data = body.isEmpty ? Data("{}".utf8) : try encoder.encode(body)
        guard data.count <= Self.maxBodyBytes else { throw AIOSError.bodyTooLarge }
        return data
    }

    private func makeRequest(path: String, method: String, body: Data?) throws -> URLRequest {
        guard let baseURL else { throw AIOSError.invalidBaseURL }
        let url = baseURL.appending(path: path)
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 30
        if let token, !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
        }
        return request
    }

    /// Perform the request and return the body, mapping HTTP status to AIOSError.
    private func send(_ request: URLRequest) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let urlError as URLError {
            throw AIOSError.transport(urlError.localizedDescription)
        } catch {
            throw AIOSError.transport(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else {
            throw AIOSError.transport("Non-HTTP response.")
        }
        switch http.statusCode {
        case 200...299:
            return data
        case 401:
            let realm = http.value(forHTTPHeaderField: "WWW-Authenticate")
            throw AIOSError.unauthorized(realm: realm)
        case 403:
            throw AIOSError.forbidden(message: Self.errorMessage(from: data))
        case 404:
            throw AIOSError.notFound(message: Self.errorMessage(from: data))
        case 405:
            throw AIOSError.methodNotAllowed
        case 429:
            throw AIOSError.rateLimited
        default:
            throw AIOSError.server(status: http.statusCode, message: Self.errorMessage(from: data))
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw AIOSError.decoding(error.localizedDescription)
        }
    }

    private static func errorMessage(from data: Data) -> String? {
        (try? JSONDecoder().decode(ErrorEnvelope.self, from: data))?.error
    }
}
