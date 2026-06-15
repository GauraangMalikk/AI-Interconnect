//
//  LineageStore.swift
//  AI Interconnect
//
//  The read model over the Lineage library. Loads the curated registry once and
//  answers the questions the UI asks: the trail behind a feature, the works behind a
//  person, the people behind a work, and the whole thing as a timeline. Pure value
//  lookups over in-memory data — no I/O, no async.
//

import Foundation
import Observation

@MainActor
@Observable
final class LineageStore {

    let people: [LineagePerson]
    let works: [LineageWork]
    let threads: [LineageThread]

    private let peopleByID: [String: LineagePerson]
    private let worksByID: [String: LineageWork]

    init(library: LineageLibraryData = LineageLibrary.data) {
        self.people = library.people.sorted { $0.name < $1.name }
        self.works = library.works
        self.threads = library.threads
        self.peopleByID = Dictionary(uniqueKeysWithValues: library.people.map { ($0.id, $0) })
        self.worksByID = Dictionary(uniqueKeysWithValues: library.works.map { ($0.id, $0) })
    }

    // MARK: - Direct lookups

    func person(_ id: String) -> LineagePerson? { peopleByID[id] }
    func work(_ id: String) -> LineageWork? { worksByID[id] }

    /// The works of a thread, in the order the thread lists them (foundation → frontier).
    /// Silently drops any unresolved id; the integrity test guarantees there are none.
    func works(in thread: LineageThread) -> [LineageWork] {
        thread.workIDs.compactMap { worksByID[$0] }
    }

    /// The people credited on a work, in credited order.
    func people(for work: LineageWork) -> [LineagePerson] {
        work.creditIDs.compactMap { peopleByID[$0] }
    }

    // MARK: - Reverse lookups (the part that makes credit traceable)

    /// Everything a person is credited on, newest first.
    func works(by person: LineagePerson) -> [LineageWork] {
        works
            .filter { $0.creditIDs.contains(person.id) }
            .sorted { $0.year > $1.year }
    }

    /// The app capabilities that stand on a person's work — so you can see, for any
    /// contributor, which features in *this* app exist because of them.
    func threads(dependingOn person: LineagePerson) -> [LineageThread] {
        let theirWorkIDs = Set(works(by: person).map(\.id))
        return threads.filter { thread in
            thread.workIDs.contains { theirWorkIDs.contains($0) }
        }
    }

    // MARK: - Views over the whole library

    /// Every work as a single chronological timeline (oldest → newest).
    var timeline: [LineageWork] {
        works.sorted { lhs, rhs in
            lhs.year != rhs.year ? lhs.year < rhs.year : lhs.title < rhs.title
        }
    }

    /// Threads grouped under the app surface they power, in a sensible display order.
    var threadsBySurface: [(surface: AppSurface, threads: [LineageThread])] {
        let order: [AppSurface] = [.app, .mlx, .appleIntelligence, .coreML, .shared]
        return order.compactMap { surface in
            let matching = threads.filter { $0.surface == surface }
            return matching.isEmpty ? nil : (surface, matching)
        }
    }

    /// Total number of distinct people credited — a small reminder of the scale.
    var contributorCount: Int { people.count }
}
