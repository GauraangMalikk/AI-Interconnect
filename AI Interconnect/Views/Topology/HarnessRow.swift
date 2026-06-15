//
//  HarnessRow.swift
//  AI Interconnect
//

import SwiftUI

struct HarnessRow: View {
    let harness: Harness

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(harness.name).font(.headline)
            if !harness.role.isEmpty {
                Text(harness.role).font(.caption).foregroundStyle(.secondary)
            }
            if !harness.defaultModels.isEmpty {
                Text("models: " + harness.defaultModels.joined(separator: ", "))
                    .font(.caption2).foregroundStyle(.tertiary)
            }
            if let boundary = harness.privacyBoundary, !boundary.isEmpty {
                Label(boundary, systemImage: "lock.shield")
                    .font(.caption2).foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
