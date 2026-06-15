//
//  DeviceRow.swift
//  AI Interconnect
//
//  Renders a device and only the controls its declared capabilities allow — mirrors
//  the hub's capability enforcement so the UI never offers an action the hub rejects.
//

import SwiftUI

struct DeviceRow: View {
    @Environment(AppState.self) private var appState
    @Environment(\.openURL) private var openURL
    let device: Device

    @State private var brightness: Double = 70
    @State private var showBrightness = false
    @State private var webTarget: WebTarget?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(device.name).font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                if device.capabilities.contains("wake") {
                    Button("Wake") { perform { await appState.hub.runAction(device: device, action: "wake") } }
                        .buttonStyle(.bordered)
                }
                if device.capabilities.contains("brightness") {
                    Button(showBrightness ? "Hide" : "Brightness") { showBrightness.toggle() }
                        .buttonStyle(.bordered)
                }
                if device.hasScreen, let control = device.control {
                    Menu("Screen") {
                        ForEach(control.urls, id: \.value) { item in
                            Button("\(item.label): \(item.value)") {
                                open(urlString: item.value, label: item.label)
                            }
                        }
                    }
                }
            }

            if showBrightness && device.capabilities.contains("brightness") {
                HStack {
                    Slider(value: $brightness, in: 0...100, step: 1)
                    Text("\(Int(brightness))%").font(.caption.monospacedDigit()).frame(width: 44)
                    Button("Set") {
                        perform { await appState.hub.setBrightness(device: device, value: Int(brightness)) }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .padding(.vertical, 4)
        .sheet(item: $webTarget) { target in
            RemoteDesktopView(target: target)
        }
    }

    private var subtitle: String {
        let caps = device.capabilities.isEmpty ? "no capabilities" : device.capabilities.joined(separator: ", ")
        return "\(device.type) · \(caps)"
    }

    private func open(urlString: String, label: String) {
        guard let url = URL(string: urlString) else { return }
        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == "http" || scheme == "https" {
            webTarget = WebTarget(url: url, label: label)
        } else {
            openURL(url)
        }
    }

    private func perform(_ operation: @escaping () async -> Void) {
        Task { await operation() }
    }
}
