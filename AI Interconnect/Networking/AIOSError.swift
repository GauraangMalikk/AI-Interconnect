//
//  AIOSError.swift
//  AI Interconnect
//
//  Typed errors for the AIOS hub client, mapped from HTTP status codes per the
//  hub contract. Note: many hub endpoints return HTTP 200 with `{ok:false,error}`
//  for *logical* failures (unknown device, capability denied) — those are NOT
//  errors here; they decode normally. Only protocol-level failures throw.
//

import Foundation

enum AIOSError: LocalizedError, Equatable {
    case invalidBaseURL
    case unauthorized(realm: String?)          // 401
    case forbidden(message: String?)           // 403 (cross-origin / disabled raw action)
    case notFound(message: String?)            // 404
    case methodNotAllowed                       // 405 (state-changing path hit with GET — a bug)
    case rateLimited                            // 429
    case server(status: Int, message: String?) // other non-2xx
    case bodyTooLarge                           // > 1 MB
    case decoding(String)
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .invalidBaseURL:
            return "The hub URL is invalid. Check it in Settings."
        case .unauthorized:
            return "The hub rejected the API token. Enter or update it in Settings."
        case let .forbidden(message):
            return message ?? "The hub refused the request (forbidden)."
        case let .notFound(message):
            return message ?? "Not found on the hub."
        case .methodNotAllowed:
            return "The hub rejected the request method (405)."
        case .rateLimited:
            return "The hub is rate limiting requests. Try again in a moment."
        case let .server(status, message):
            return message ?? "Hub returned HTTP \(status)."
        case .bodyTooLarge:
            return "Request body exceeds the hub's 1 MB limit."
        case let .decoding(detail):
            return "Couldn't read the hub's response: \(detail)"
        case let .transport(detail):
            return "Couldn't reach the hub: \(detail)"
        }
    }

    /// True when re-sending after a delay is reasonable.
    var isRetryable: Bool {
        if case .rateLimited = self { return true }
        return false
    }

    /// True when the user should be prompted for a token.
    var requiresToken: Bool {
        if case .unauthorized = self { return true }
        return false
    }
}
