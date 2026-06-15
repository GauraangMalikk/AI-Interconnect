//
//  MessageBubble.swift
//  AI Interconnect
//

import SwiftUI

struct MessageBubble: View {
    let message: ChatMessage

    private var isUser: Bool { message.role == .user }

    var body: some View {
        HStack(alignment: .top) {
            if isUser { Spacer(minLength: 48) }
            VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
                bubble
                if let backend = message.backend, !isUser {
                    Text(backend.displayName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            if !isUser { Spacer(minLength: 48) }
        }
    }

    @ViewBuilder
    private var bubble: some View {
        if let error = message.errorText, message.text.isEmpty {
            Label(error, systemImage: "exclamationmark.triangle")
                .font(.callout)
                .foregroundStyle(.red)
                .padding(10)
                .background(.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
        } else if message.isStreaming && message.text.isEmpty {
            ProgressView()
                .controlSize(.small)
                .padding(12)
                .background(bubbleColor, in: RoundedRectangle(cornerRadius: 14))
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text(message.text)
                    .textSelection(.enabled)
                if let error = message.errorText {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            .padding(10)
            .foregroundStyle(isUser ? Color.white : Color.primary)
            .background(bubbleColor, in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private var bubbleColor: Color {
        isUser ? Color.accentColor : Color.gray.opacity(0.18)
    }
}
