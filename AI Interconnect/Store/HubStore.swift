//
//  HubStore.swift
//  AI Interconnect
//
//  Drives the Hub + Topology tabs: loads directory data from the AIOS hub and runs
//  scenes/actions/commands. Surfaces auth failures so the UI can prompt for a token.
//

import Foundation
import Observation

@MainActor
@Observable
final class HubStore {
    private let client: AIOSClient

    private(set) var status: HubStatus?
    private(set) var devices: [Device] = []
    private(set) var scenes: [HubScene] = []
    private(set) var screens: [Screen] = []
    private(set) var topology: Topology?

    private(set) var isLoading = false
    private(set) var lastError: String?
    /// Set when the hub returns 401 — the UI should prompt for a token.
    var needsToken = false
    private(set) var isConnected = false

    /// Most recent action/scene results, newest first, for the activity log.
    private(set) var activity: [ActivityEntry] = []

    struct ActivityEntry: Identifiable, Sendable {
        let id = UUID()
        let title: String
        let detail: String
        let ok: Bool
        let dryRun: Bool
    }

    init(client: AIOSClient) {
        self.client = client
    }

    func refreshAll() async {
        isLoading = true
        lastError = nil
        defer { isLoading = false }
        do {
            // Status first — establishes connectivity and auth state.
            status = try await client.status()
            isConnected = true
            async let devicesCall = client.devices()
            async let scenesCall = client.scenes()
            async let screensCall = client.screens()
            async let topologyCall = client.topology()
            devices = try await devicesCall
            scenes = try await scenesCall
            screens = try await screensCall
            topology = try await topologyCall
        } catch {
            handle(error)
        }
    }

    func refreshStatus() async {
        do {
            status = try await client.status()
            isConnected = true
            lastError = nil
        } catch {
            handle(error)
        }
    }

    func runScene(_ scene: HubScene) async {
        do {
            let response = try await client.runScene(id: scene.id)
            let okCount = response.results.filter { $0.ok }.count
            record(
                title: "Scene: \(scene.name)",
                detail: "\(okCount)/\(response.results.count) steps ok",
                ok: okCount == response.results.count,
                dryRun: response.results.contains { $0.dryRun }
            )
        } catch {
            handle(error)
        }
    }

    func runAction(device: Device, action: String, params: [String: JSONValue]? = nil, value: Int? = nil, target: String? = nil) async {
        do {
            let result = try await client.runAction(device: device.id, action: action, params: params, value: value, target: target)
            record(
                title: "\(device.name) · \(action)",
                detail: result.message ?? result.error ?? (result.ok ? "ok" : "failed"),
                ok: result.ok,
                dryRun: result.dryRun
            )
        } catch {
            handle(error)
        }
    }

    func setBrightness(device: Device, value: Int) async {
        do {
            let result = try await client.setBrightness(device: device.id, value: value)
            record(
                title: "\(device.name) · brightness \(value)%",
                detail: result.message ?? (result.ok ? "ok" : "failed"),
                ok: result.ok,
                dryRun: result.dryRun
            )
        } catch {
            handle(error)
        }
    }

    func sendCommand(_ text: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            let response = try await client.command(text: trimmed)
            let detail: String
            if response.mode == .unmatched {
                detail = "no rule matched"
            } else {
                detail = "mode: \(response.mode.label)"
            }
            record(title: "Command: \(trimmed)", detail: detail, ok: response.ok, dryRun: false)
        } catch {
            handle(error)
        }
    }

    func clearError() { lastError = nil }

    // MARK: - Helpers

    private func record(title: String, detail: String, ok: Bool, dryRun: Bool) {
        activity.insert(ActivityEntry(title: title, detail: detail, ok: ok, dryRun: dryRun), at: 0)
        if activity.count > 50 { activity.removeLast(activity.count - 50) }
    }

    private func handle(_ error: Error) {
        if let aiosError = error as? AIOSError {
            if aiosError.requiresToken { needsToken = true }
            lastError = aiosError.errorDescription
        } else {
            lastError = error.localizedDescription
        }
    }
}
