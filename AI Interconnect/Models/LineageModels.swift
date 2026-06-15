//
//  LineageModels.swift
//  AI Interconnect
//
//  The data model for the Lineage library — a credit graph that traces each AI
//  capability in this app back to the people whose work made it possible.
//
//  AI is not just a machine you run: it is a global-scale collaboration. Every
//  backend in this app (MLX, Apple Intelligence, Core ML) stands on a chain of
//  human breakthroughs. The Lineage library keeps that trail legible — linking
//  each feature to the works that inspired it, and each work to its people.
//
//  Three node types form the graph:
//    • LineagePerson — a human contributor.
//    • LineageWork   — a paper / system / model / technique they created, which
//                      credits one or more people.
//    • LineageThread — a capability in *this* app, expressed as an ordered trail
//                      of works (the spine of breakthroughs it stands on).
//
//  All types are Codable so the library can be exported to / imported from JSON,
//  Identifiable for SwiftUI lists, and Sendable so they cross isolation cleanly.
//

import Foundation

// MARK: - Person

/// A human who contributed to the science or engineering behind AI.
///
/// The Lineage value types are `nonisolated`: they are immutable `Sendable` data with
/// no UI or actor state, read freely by the `nonisolated` library, the `@MainActor`
/// store, and JSON export alike.
nonisolated struct LineagePerson: Identifiable, Codable, Hashable, Sendable {
    let id: String
    /// Full name as the person is commonly credited.
    let name: String
    /// One short line: what this person is most known for in this trail.
    let knownFor: String
    /// Where they did the work (lab, company, university). Optional.
    let affiliation: String?
    /// A stable link to learn more (Wikipedia / homepage / scholar). Optional —
    /// we link only where we are confident the destination is correct.
    let link: URL?

    init(id: String, name: String, knownFor: String, affiliation: String? = nil, link: URL? = nil) {
        self.id = id
        self.name = name
        self.knownFor = knownFor
        self.affiliation = affiliation
        self.link = link
    }
}

// MARK: - Work

/// What kind of artifact a work is — used to group and badge the trail.
nonisolated enum WorkKind: String, Codable, Hashable, Sendable, CaseIterable {
    case paper          // a research paper / publication
    case technique      // a method or algorithm
    case system         // a framework / runtime / toolchain
    case model          // a concrete trained model
    case idea           // a foundational concept

    var label: String {
        switch self {
        case .paper: return "Paper"
        case .technique: return "Technique"
        case .system: return "System"
        case .model: return "Model"
        case .idea: return "Idea"
        }
    }

    /// An SF Symbol that reads at a glance.
    var symbol: String {
        switch self {
        case .paper: return "doc.text"
        case .technique: return "function"
        case .system: return "cpu"
        case .model: return "brain"
        case .idea: return "lightbulb"
        }
    }
}

/// A single contribution — the unit of credit. Each work credits the people who
/// created it (the `creditIDs`, in credited order) and records where it came from.
nonisolated struct LineageWork: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let title: String
    /// Year the work first appeared.
    let year: Int
    let kind: WorkKind
    /// What this work contributed, in one or two plain sentences.
    let summary: String
    /// People credited for this work, in the order they are usually listed.
    let creditIDs: [String]
    /// The citable source: paper title + venue, repo, or model card. Free text so
    /// the trail stays verifiable even when there is no clean URL.
    let source: String?
    /// A link to the source where one is known and trustworthy. Optional.
    let link: URL?

    init(
        id: String,
        title: String,
        year: Int,
        kind: WorkKind,
        summary: String,
        creditIDs: [String],
        source: String? = nil,
        link: URL? = nil
    ) {
        self.id = id
        self.title = title
        self.year = year
        self.kind = kind
        self.summary = summary
        self.creditIDs = creditIDs
        self.source = source
        self.link = link
    }
}

// MARK: - Thread

/// Which surface of *this* app a lineage thread powers, so the trail is grounded
/// in something the user can actually run here.
nonisolated enum AppSurface: String, Codable, Hashable, Sendable, CaseIterable {
    case mlx                // the MLX on-device backend
    case appleIntelligence  // the Foundation Models backend
    case coreML             // the Core ML backend
    case shared             // shared foundations every backend stands on
    case app                // the app itself — the collaboration continued here

    var label: String {
        switch self {
        case .mlx: return "MLX backend"
        case .appleIntelligence: return "Apple Intelligence"
        case .coreML: return "Core ML backend"
        case .shared: return "Shared foundations"
        case .app: return "This app"
        }
    }

    var symbol: String {
        switch self {
        case .mlx: return "memorychip"
        case .appleIntelligence: return "apple.logo"
        case .coreML: return "cpu"
        case .shared: return "square.stack.3d.up"
        case .app: return "app.connected.to.app.below.fill"
        }
    }
}

/// A capability in this app, told as an ordered trail of works — the spine of
/// breakthroughs it stands on. Tapping through a thread is how a user follows the
/// credit from a feature they use to the people who made it possible.
nonisolated struct LineageThread: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let title: String
    /// The app surface this thread powers.
    let surface: AppSurface
    /// One paragraph: how this capability came to exist, in human terms.
    let narrative: String
    /// The works in this trail, ordered oldest → newest (foundation → frontier).
    let workIDs: [String]

    init(id: String, title: String, surface: AppSurface, narrative: String, workIDs: [String]) {
        self.id = id
        self.title = title
        self.surface = surface
        self.narrative = narrative
        self.workIDs = workIDs
    }
}

// MARK: - Library container

/// The whole library in one Codable value, so it can round-trip to JSON for
/// export, sharing, or contribution. The app's source of truth is the Swift
/// registry in `LineageLibrary`; this type is what you'd serialize it as.
nonisolated struct LineageLibraryData: Codable, Sendable {
    var people: [LineagePerson]
    var works: [LineageWork]
    var threads: [LineageThread]
}
