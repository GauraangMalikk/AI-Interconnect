//
//  LineageTests.swift
//  AI InterconnectTests
//
//  Integrity tests for the Lineage credit library. These exist so the library can
//  grow safely: the moment someone adds a person, work, or thread with a dangling or
//  duplicate id, the build goes red and tells them exactly what's wrong. Curating
//  credit is the whole point — these tests keep that curation honest.
//

import XCTest
@testable import AI_Interconnect

@MainActor
final class LineageTests: XCTestCase {

    private let people = LineageLibrary.people
    private let works = LineageLibrary.works
    private let threads = LineageLibrary.threads

    private var personIDs: Set<String> { Set(people.map(\.id)) }
    private var workIDs: Set<String> { Set(works.map(\.id)) }

    // MARK: - Uniqueness

    func testIDsAreUnique() {
        XCTAssertEqual(personIDs.count, people.count, "Duplicate person id in the library.")
        XCTAssertEqual(workIDs.count, works.count, "Duplicate work id in the library.")
        XCTAssertEqual(Set(threads.map(\.id)).count, threads.count, "Duplicate thread id in the library.")
    }

    // MARK: - Every reference resolves

    func testEveryWorkCreditsExistingPeople() {
        for work in works {
            XCTAssertFalse(work.creditIDs.isEmpty, "Work '\(work.id)' credits nobody.")
            for id in work.creditIDs {
                XCTAssertTrue(personIDs.contains(id),
                              "Work '\(work.id)' credits unknown person '\(id)'.")
            }
        }
    }

    func testEveryThreadReferencesExistingWorks() {
        for thread in threads {
            XCTAssertFalse(thread.workIDs.isEmpty, "Thread '\(thread.id)' has no works.")
            for id in thread.workIDs {
                XCTAssertTrue(workIDs.contains(id),
                              "Thread '\(thread.id)' references unknown work '\(id)'.")
            }
        }
    }

    /// No orphan people: every credited person must attach to at least one work, so
    /// credit always points at something concrete.
    func testNoOrphanPeople() {
        let creditedSomewhere = Set(works.flatMap(\.creditIDs))
        for person in people {
            XCTAssertTrue(creditedSomewhere.contains(person.id),
                          "Person '\(person.id)' is in the roster but credited on no work.")
        }
    }

    // MARK: - Sanity

    func testYearsAreReasonable() {
        for work in works {
            XCTAssertGreaterThanOrEqual(work.year, 1900, "Work '\(work.id)' has an implausible year.")
            XCTAssertLessThanOrEqual(work.year, 2100, "Work '\(work.id)' has an implausible year.")
        }
    }

    func testTransformerIsAnchored() {
        // The single most load-bearing work — guard its credit explicitly.
        guard let transformer = works.first(where: { $0.id == "transformer-2017" }) else {
            return XCTFail("The Transformer work went missing.")
        }
        XCTAssertEqual(transformer.year, 2017)
        XCTAssertTrue(transformer.creditIDs.contains("vaswani"))
    }

    func testThisAppCreditsItsBuilders() {
        // The self-referential entry: the collaboration, continued here.
        guard let app = works.first(where: { $0.id == "ai-interconnect-2026" }) else {
            return XCTFail("The app's own lineage entry went missing.")
        }
        XCTAssertEqual(Set(app.creditIDs), ["gauraang", "claude"])
    }

    // MARK: - Store behavior

    func testReverseLookupFindsDependentFeatures() {
        let store = LineageStore()
        guard let vaswani = store.person("vaswani") else { return XCTFail("Missing Vaswani.") }
        // Vaswani is credited on the Transformer, which the MLX backend stands on.
        let dependents = store.threads(dependingOn: vaswani).map(\.id)
        XCTAssertTrue(dependents.contains("mlx"),
                      "The MLX trail should depend on the Transformer's authors.")
    }

    func testTimelineIsChronological() {
        let store = LineageStore()
        let years = store.timeline.map(\.year)
        XCTAssertEqual(years, years.sorted(), "Timeline must run oldest → newest.")
    }

    func testThreadsCoverEveryAppSurface() {
        let store = LineageStore()
        let covered = Set(store.threads.map(\.surface))
        for surface in AppSurface.allCases {
            XCTAssertTrue(covered.contains(surface),
                          "No thread covers the '\(surface.label)' surface.")
        }
    }

    // MARK: - JSON round-trip (the library is portable)

    func testLibraryRoundTripsThroughJSON() throws {
        let data = try JSONEncoder().encode(LineageLibrary.data)
        let restored = try JSONDecoder().decode(LineageLibraryData.self, from: data)
        XCTAssertEqual(restored.people.count, people.count)
        XCTAssertEqual(restored.works.count, works.count)
        XCTAssertEqual(restored.threads.count, threads.count)
    }
}
