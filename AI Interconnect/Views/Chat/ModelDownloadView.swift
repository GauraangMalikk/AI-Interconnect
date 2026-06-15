//
//  ModelDownloadView.swift
//  AI Interconnect
//
//  Overlay shown while a backend downloads/loads its model.
//

import SwiftUI

struct ModelDownloadView: View {
    let backend: InferenceBackend
    let progress: Double
    let modelName: String?

    var body: some View {
        VStack(spacing: 14) {
            ProgressView(value: progress)
                .frame(maxWidth: 260)
            Text("Preparing \(backend.displayName)")
                .font(.headline)
            if let modelName {
                Text(modelName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text("\(Int(progress * 100))%")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
        .shadow(radius: 12)
    }
}
