//
//  LineageView.swift
//  AI Interconnect
//
//  The Lineage tab — a browsable credit trail from each capability in this app back
//  to the people whose work made it possible. The navigation reads as a sentence:
//
//      a feature  →  the works it stands on  →  the people who made them  →  their work
//
//  All three node types (LineageThread / LineageWork / LineagePerson) are registered
//  as value-based navigation destinations on the root stack, so any child view can
//  push deeper into the graph just by linking a value.
//

import SwiftUI

struct LineageView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        let store = appState.lineage

        NavigationStack {
            List {
                manifesto(store)

                ForEach(store.threadsBySurface, id: \.surface) { group in
                    Section {
                        ForEach(group.threads) { thread in
                            NavigationLink(value: thread) { ThreadRow(thread: thread) }
                        }
                    } header: {
                        Label(group.surface.label, systemImage: group.surface.symbol)
                    }
                }

                Section("Browse the whole library") {
                    NavigationLink {
                        PeopleListView(store: store)
                    } label: {
                        Label("All \(store.contributorCount) contributors", systemImage: "person.2")
                    }
                    NavigationLink {
                        LineageTimelineView(store: store)
                    } label: {
                        Label("Timeline of breakthroughs", systemImage: "calendar.day.timeline.left")
                    }
                }
            }
            .navigationTitle("Lineage")
            .navigationDestination(for: LineageThread.self) { ThreadDetailView(thread: $0) }
            .navigationDestination(for: LineageWork.self) { WorkDetailView(work: $0) }
            .navigationDestination(for: LineagePerson.self) { PersonDetailView(person: $0) }
        }
    }

    private func manifesto(_ store: LineageStore) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text("AI is not a machine you run.")
                    .font(.title3.bold())
                Text("It's the largest collaboration in human history — thousands of people, across decades, each adding one idea the next built on. When you chat here, you're running all of their work. This is the trail back to them.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text("Pick a feature to follow the credit, person by person.")
                    .font(.footnote)
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 4)
        }
    }
}

// MARK: - Rows

/// A thread row: the capability and a one-line hint of where it leads.
private struct ThreadRow: View {
    let thread: LineageThread

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(thread.title).font(.body.weight(.medium))
            Text("\(thread.workIDs.count) works in the trail")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
