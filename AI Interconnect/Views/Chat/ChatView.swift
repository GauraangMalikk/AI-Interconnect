//
//  ChatView.swift
//  AI Interconnect
//
//  Local chat UI. Streams tokens from whichever backend the coordinator resolves,
//  shows backend availability, and surfaces model download progress.
//

import SwiftUI

struct ChatView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var chat = appState.chat
        let coordinator = appState.coordinator

        NavigationStack {
            VStack(spacing: 0) {
                messageList(chat: chat)
                Divider()
                banner(coordinator: coordinator, chat: chat)
                inputBar(chat: chat)
            }
            .navigationTitle("Chat")
            .toolbar {
                ToolbarItem(placement: .primaryAction) { BackendPicker() }
                ToolbarItem(placement: .secondaryAction) {
                    Button {
                        chat.clear()
                    } label: {
                        Label("New Chat", systemImage: "square.and.pencil")
                    }
                }
            }
            .overlay {
                if let backend = coordinator.preparing {
                    ModelDownloadView(
                        backend: backend,
                        progress: coordinator.prepareProgress,
                        modelName: coordinator.modelInfo(for: backend)?.displayName
                    )
                }
            }
        }
        .task { await coordinator.refreshAvailability() }
    }

    // MARK: - Message list

    @ViewBuilder
    private func messageList(chat: ChatStore) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                if chat.conversation.messages.isEmpty {
                    emptyState
                        .frame(maxWidth: .infinity, minHeight: 360)
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(chat.conversation.messages) { message in
                            MessageBubble(message: message).id(message.id)
                        }
                    }
                    .padding()
                }
            }
            .onChange(of: chat.conversation.messages.last?.text) {
                scrollToBottom(proxy: proxy, chat: chat)
            }
            .onChange(of: chat.conversation.messages.count) {
                scrollToBottom(proxy: proxy, chat: chat)
            }
        }
    }

    private func scrollToBottom(proxy: ScrollViewProxy, chat: ChatStore) {
        guard let last = chat.conversation.messages.last else { return }
        withAnimation(.easeOut(duration: 0.15)) {
            proxy.scrollTo(last.id, anchor: .bottom)
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("On-device chat", systemImage: "bubble.left.and.text.bubble.right")
        } description: {
            Text("Runs locally on this device. Pick a backend from the top-right menu.")
        } actions: {
            VStack(spacing: 6) {
                ForEach(["Summarize the AIOS privacy zones", "What can run locally vs. on the building GPU?"], id: \.self) { prompt in
                    Button(prompt) {
                        appState.chat.input = prompt
                        appState.chat.send()
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    // MARK: - Banner + input

    @ViewBuilder
    private func banner(coordinator: InferenceCoordinator, chat: ChatStore) -> some View {
        if let availability = coordinator.availability[coordinator.selected],
           case let .unavailable(reason) = availability {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                Text("\(coordinator.selected.displayName): \(reason)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal).padding(.vertical, 6)
            .background(.orange.opacity(0.10))
        } else if let resolved = chat.resolvedBackend, resolved != coordinator.selected {
            HStack(spacing: 8) {
                Image(systemName: "arrow.triangle.branch").foregroundStyle(.blue)
                Text("Fell back to \(resolved.displayName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal).padding(.vertical, 6)
            .background(.blue.opacity(0.08))
        }
    }

    private func inputBar(chat: ChatStore) -> some View {
        @Bindable var chat = chat
        return HStack(alignment: .bottom, spacing: 8) {
            TextField("Message", text: $chat.input, axis: .vertical)
                .lineLimit(1...5)
                .textFieldStyle(.roundedBorder)
                .onSubmit { chat.send() }
            if chat.isGenerating {
                Button {
                    chat.stop()
                } label: {
                    Image(systemName: "stop.circle.fill").font(.title2)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.red)
            } else {
                Button {
                    chat.send()
                } label: {
                    Image(systemName: "arrow.up.circle.fill").font(.title2)
                }
                .buttonStyle(.plain)
                .disabled(chat.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding()
    }
}
