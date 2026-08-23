import Foundation

/// Whether the store holds the owner's real farm evidence or synthetic demo fixtures.
///
/// Decided once, on first run, and persisted rather than inferred from the store's
/// contents: an owner who deletes their last farm must never be silently re-seeded
/// with demo data. That is AGENTS.md rule 6 applied to app state — unassigned is
/// safer than wrong.
enum StoreMode: String {
    /// First launch. The owner has not chosen yet. Nothing is seeded.
    case unchosen
    /// Synthetic fixtures. Today's shipped behavior, and it must stay visibly
    /// labelled as demo everywhere it appears (AGENTS.md rule 13).
    case demo
    /// Real data. Seeding never runs. Entry point is promptable farm creation.
    case owner

    /// The `@AppStorage` key every screen that reads or writes the mode shares.
    static let storageKey = "sekebun.store-mode"

    /// The mode actually in effect for this launch.
    ///
    /// `--ui-testing` always resolves to `.demo`. That flag already swaps in an
    /// in-memory store for `SekebunUITests`; extending it to also pin the mode means
    /// the automated demo-flow UI tests keep seeing seeded, labelled demo data on
    /// every run, regardless of whatever mode a previous run left in `UserDefaults`
    /// on the same simulator.
    static func effective(storedRawValue: String, arguments: [String]) -> StoreMode {
        guard !arguments.contains("--ui-testing") else { return .demo }
        return StoreMode(rawValue: storedRawValue) ?? .unchosen
    }

    /// Whether launch should run `CP1Fixtures.seedIfNeeded`.
    ///
    /// This is Design rule 1 of Slice B, made explicit and unit-testable: seeding
    /// happens only in `.demo`. `--skip-seed` remains the absolute override so the
    /// existing test suite is unaffected by any of this.
    static func shouldSeedDemoFixtures(storedRawValue: String, arguments: [String]) -> Bool {
        guard !arguments.contains("--skip-seed") else { return false }
        return effective(storedRawValue: storedRawValue, arguments: arguments) == .demo
    }
}
