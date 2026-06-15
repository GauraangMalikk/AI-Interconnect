//
//  ScreenRow.swift
//  AI Interconnect
//

import SwiftUI

struct ScreenRow: View {
    @Environment(\.openURL) private var openURL
    let screen: Screen

    @State private var webTarget: WebTarget?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                Text(screen.name).font(.headline)
                Text(screen.type).font(.caption).foregroundStyle(.secondary)
            }
            if let control = screen.control {
                HStack(spacing: 8) {
                    ForEach(control.urls, id: \.value) { item in
                        Button(item.label) {
                            open(urlString: item.value, label: item.label)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
        .padding(.vertical, 2)
        .sheet(item: $webTarget) { target in
            RemoteDesktopView(target: target)
        }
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
}
