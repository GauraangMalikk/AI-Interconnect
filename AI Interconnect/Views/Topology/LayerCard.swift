//
//  LayerCard.swift
//  AI Interconnect
//
//  Read-only card for one AIOS topology layer. Colors follow the project's privacy
//  zones: green = Lab/Home (private), orange = Building (shared), red = Internet.
//

import SwiftUI

struct LayerCard: View {
    let title: String
    let accent: Color
    let value: JSONValue?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle().fill(accent).frame(width: 10, height: 10)
                Text(title).font(.headline)
            }
            let lines = value?.displayLines() ?? []
            if lines.isEmpty {
                Text("—").foregroundStyle(.tertiary)
            } else {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(accent.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
    }
}
