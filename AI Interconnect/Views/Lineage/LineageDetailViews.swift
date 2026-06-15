//
//  LineageDetailViews.swift
//  AI Interconnect
//
//  The destinations the Lineage tab pushes to: a thread (the trail), a work (one
//  contribution and its people), a person (what they made and what here depends on
//  it), plus the full people list and the timeline. Each view reads the store from
//  the environment and links deeper by value, so the credit graph is walkable in
//  every direction.
//

import SwiftUI

// MARK: - Thread → the trail of works

struct ThreadDetailView: View {
    @Environment(AppState.self) private var appState
    let thread: LineageThread

    var body: some View {
        let store = appState.lineage
        let works = store.works(in: thread)

        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label(thread.surface.label, systemImage: thread.surface.symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(thread.narrative)
                        .font(.callout)
                }
                .padding(.vertical, 2)
            }

            Section("The trail — foundation to frontier") {
                ForEach(Array(works.enumerated()), id: \.element.id) { index, work in
                    NavigationLink(value: work) {
                        TrailStepRow(step: index + 1, total: works.count, work: work, store: store)
                    }
                }
            }
        }
        .navigationTitle(thread.title)
    }
}

/// A numbered step in a thread's trail — shows the rung and who's on it.
private struct TrailStepRow: View {
    let step: Int
    let total: Int
    let work: LineageWork
    let store: LineageStore

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(step)")
                .font(.caption.monospacedDigit().weight(.bold))
                .foregroundStyle(.secondary)
                .frame(width: 22, height: 22)
                .background(.tint.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text("\(work.title) · \(String(work.year))")
                    .font(.subheadline.weight(.medium))
                Text(creditLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private var creditLine: String {
        let names = store.people(for: work).map(\.name)
        switch names.count {
        case 0: return work.kind.label
        case 1: return names[0]
        case 2: return "\(names[0]) & \(names[1])"
        default: return "\(names[0]), \(names[1]) +\(names.count - 2) more"
        }
    }
}

// MARK: - Work → its people

struct WorkDetailView: View {
    @Environment(AppState.self) private var appState
    let work: LineageWork

    var body: some View {
        let store = appState.lineage
        let people = store.people(for: work)

        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Label(work.kind.label, systemImage: work.kind.symbol)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(.tint.opacity(0.12), in: Capsule())
                        Text(String(work.year))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Text(work.summary).font(.callout)
                    if let source = work.source {
                        Text(source)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let link = work.link {
                        Link(destination: link) {
                            Label("Read the source", systemImage: "arrow.up.right.square")
                        }
                        .font(.callout)
                    }
                }
                .padding(.vertical, 2)
            }

            Section(people.count == 1 ? "The person behind it" : "The people behind it") {
                ForEach(people) { person in
                    NavigationLink(value: person) { PersonRow(person: person) }
                }
            }
        }
        .navigationTitle(work.title)
    }
}

// MARK: - Person → what they made, and what here stands on it

struct PersonDetailView: View {
    @Environment(AppState.self) private var appState
    let person: LineagePerson

    var body: some View {
        let store = appState.lineage
        let works = store.works(by: person)
        let dependents = store.threads(dependingOn: person)

        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(person.knownFor).font(.callout)
                    if let affiliation = person.affiliation {
                        Label(affiliation, systemImage: "building.columns")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let link = person.link {
                        Link(destination: link) {
                            Label("Learn more", systemImage: "arrow.up.right.square")
                        }
                        .font(.callout)
                    }
                }
                .padding(.vertical, 2)
            }

            if !works.isEmpty {
                Section("Credited on") {
                    ForEach(works) { work in
                        NavigationLink(value: work) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(work.title) · \(String(work.year))")
                                    .font(.subheadline.weight(.medium))
                                Text(work.kind.label)
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            if !dependents.isEmpty {
                Section("What in this app stands on their work") {
                    ForEach(dependents) { thread in
                        NavigationLink(value: thread) {
                            Label(thread.title, systemImage: thread.surface.symbol)
                                .font(.subheadline)
                        }
                    }
                }
            }
        }
        .navigationTitle(person.name)
    }
}

// MARK: - The full roster

struct PeopleListView: View {
    let store: LineageStore
    @State private var query = ""

    private var filtered: [LineagePerson] {
        guard !query.isEmpty else { return store.people }
        let q = query.lowercased()
        return store.people.filter {
            $0.name.lowercased().contains(q) || $0.knownFor.lowercased().contains(q)
        }
    }

    var body: some View {
        List {
            Section {
                ForEach(filtered) { person in
                    NavigationLink(value: person) { PersonRow(person: person) }
                }
            } footer: {
                Text("Every name here is someone real. Credit is curated and incomplete by nature — corrections and additions are welcome.")
            }
        }
        .navigationTitle("Contributors")
        .searchable(text: $query, prompt: "Search people")
    }
}

// MARK: - Timeline

struct LineageTimelineView: View {
    let store: LineageStore

    var body: some View {
        List {
            ForEach(store.timeline) { work in
                NavigationLink(value: work) {
                    HStack(alignment: .top, spacing: 12) {
                        Text(String(work.year))
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.tint)
                            .frame(width: 40, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(work.title).font(.subheadline.weight(.medium))
                            Text(creditLine(for: work))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .navigationTitle("Timeline")
    }

    private func creditLine(for work: LineageWork) -> String {
        let names = store.people(for: work).map(\.name)
        guard let first = names.first else { return work.kind.label }
        return names.count == 1 ? first : "\(first) +\(names.count - 1)"
    }
}

// MARK: - Shared row

/// A person row used across the work, people, and search lists.
private struct PersonRow: View {
    let person: LineagePerson

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(person.name).font(.body.weight(.medium))
            Text(person.knownFor)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
