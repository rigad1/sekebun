import Foundation
import SwiftData

/// Reads and writes the one active dashboard spec per crop.
///
/// A crop with no spec is not broken — it opens on its template. The spec is
/// created the first time the owner actually changes something, so the store never
/// fills up with rows that only restate a default.
@MainActor
enum DashboardSpecStore {

    /// The composition to render: the confirmed spec if there is one, otherwise the
    /// crop's template. A stored spec is repaired before rendering rather than
    /// trusted blindly — a build that removed a module must not blank the screen.
    static func modules(for crop: Crop) -> [ModuleInstance] {
        guard let spec = activeSpec(for: crop) else {
            return DefaultDashboards.modules(for: crop)
        }
        let repaired = DashboardValidator.repaired(spec.modules)
        return repaired.isEmpty ? DefaultDashboards.modules(for: crop) : repaired
    }

    static func activeSpec(for crop: Crop) -> DashboardSpec? {
        crop.dashboardSpecs
            .filter { !$0.isArchived }
            .max { $0.updatedAt < $1.updatedAt }
    }

    static func goal(for crop: Crop) -> String {
        activeSpec(for: crop)?.goal ?? defaultGoal(for: crop)
    }

    /// The template's own words, so the tune sheet always opens showing what this
    /// screen is currently for — even before anyone has typed a goal.
    static func defaultGoal(for crop: Crop) -> String {
        switch crop.type {
        case .sawit:
            crop.programs.contains { !$0.isArchived }
                ? "Track the replant: land cleared, plan pace, and whether production funds it"
                : "Track whether this block is paying and when the next round is due"
        case .durian:
            crop.currentStage == .preparation || crop.currentStage == .growing
                ? "Control cost and watch pests until the first harvest"
                : "Track whether this block is paying and when the next round is due"
        case .kopi, .padi:
            "Legacy crop"
        }
    }

    static func validationContext(for crop: Crop, allowsNonProposableModules: Bool = true) -> DashboardValidationContext {
        DashboardValidationContext(
            blockIDs: Set(crop.blocks.map(\.id)),
            allowsNonProposableModules: allowsNonProposableModules
        )
    }

    /// Confirms a composition. Validation runs first, so a spec on disk is always a
    /// spec that satisfies the grammar.
    @discardableResult
    static func apply(
        modules: [ModuleInstance],
        goal: String? = nil,
        to crop: Crop,
        source: DashboardRevision.Source,
        summary: String,
        in context: ModelContext,
        at date: Date = Date(),
        saveChanges: Bool = true
    ) throws -> DashboardSpec {
        // Non-proposable modules are allowed here whatever the source: the rule is
        // about what a *compiler* may select, and the compiler already filters them
        // out. By the time a composition reaches the store an owner has confirmed
        // it, and a superseded module they already had should not block them.
        let errors = DashboardValidator.validate(
            modules,
            context: validationContext(for: crop, allowsNonProposableModules: true)
        )
        guard errors.isEmpty else {
            throw DashboardSpecError.invalidComposition(errors)
        }

        let spec: DashboardSpec
        if let existing = activeSpec(for: crop) {
            existing.apply(
                modules: modules,
                goal: goal,
                source: source,
                summary: summary,
                at: date
            )
            spec = existing
        } else {
            let created = DashboardSpec(
                crop: crop,
                goal: goal ?? defaultGoal(for: crop),
                modules: modules,
                source: source,
                summary: summary,
                createdAt: date
            )
            context.insert(created)
            spec = created
        }

        if saveChanges {
            do { try context.save() } catch { context.rollback(); throw error }
        }
        return spec
    }

    /// Undo is not a special path: it re-applies a revision that already exists.
    @discardableResult
    static func revert(
        to revision: DashboardRevision,
        crop: Crop,
        in context: ModelContext,
        at date: Date = Date()
    ) throws -> DashboardSpec {
        try apply(
            modules: revision.modulesSnapshot,
            goal: revision.goal,
            to: crop,
            source: .manual,
            summary: "Reverted to the version from \(SekebunFormatters.day(revision.date, relativeTo: date))",
            in: context,
            at: date
        )
    }
}

enum DashboardSpecError: LocalizedError {
    case invalidComposition([DashboardValidationError])

    var errorDescription: String? {
        switch self {
        case .invalidComposition(let errors):
            errors.first.map(\.description) ?? "This dashboard composition is not valid."
        }
    }
}
