import SwiftData
import SwiftUI

/// Reshape one crop's dashboard by hand.
///
/// Manual mode exists so no capability is ever behind the AI: reorder, remove, and
/// add from the catalog with a plain list, no prompt required. The goal sits at the
/// top in the owner's own words, because that is what a later prompt will be tuning.
struct DashboardTuneSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let crop: Crop
    /// A stage-transition nudge opens the sheet with the ask already typed.
    var prefilledPrompt: String?

    @State private var modules: [ModuleInstance] = []
    @State private var goal: String = ""
    @State private var prompt: String = ""
    @State private var diff: DashboardTuneCompiler.Diff?
    /// Whether the composition in hand came from an ask or from dragging rows.
    /// The revision records which, so history reads honestly later.
    @State private var source: DashboardRevision.Source = .manual
    @State private var errorMessage: String?
    @State private var showsHistory = false

    private var validationErrors: [DashboardValidationError] {
        DashboardValidator.validate(
            modules,
            context: DashboardSpecStore.validationContext(for: crop)
        )
    }

    /// Catalog entries not already placed. Superseded modules never appear here even
    /// though a stored spec may still contain one.
    private var availableEntries: [DashboardModuleEntry] {
        let placed = Set(modules.map(\.moduleID))
        return ModuleCatalog.proposable.filter { !placed.contains($0.id.rawValue) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(goal)
                        .font(SekebunTypography.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } header: {
                    Text("What this screen is for")
                } footer: {
                    Text("Your own words from when you set it up.")
                }

                Section {
                    TextField("Ask for a change — \"add rainfall to observations\"", text: $prompt, axis: .vertical)
                        .font(SekebunTypography.body)
                        .lineLimit(1...4)
                        .accessibilityIdentifier("tune-prompt")
                    Button("Read it") { readPrompt() }
                        .disabled(prompt.trimmingCharacters(in: .whitespacesAndNewlines).count < 4)
                        .accessibilityIdentifier("tune-read-prompt")
                } header: {
                    Text("Change it by asking")
                } footer: {
                    Text("Sekebun proposes a change; you confirm it. Everything below stays editable by hand.")
                }

                if let diff, !diff.isEmpty {
                    diffSection(diff)
                }

                Section {
                    ForEach(modules) { instance in
                        moduleRow(instance)
                    }
                    .onMove { source, destination in
                        modules.move(fromOffsets: source, toOffset: destination)
                    }
                    .onDelete { offsets in
                        modules.remove(atOffsets: offsets)
                    }
                } header: {
                    Text("On this dashboard")
                } footer: {
                    Text("Modules always render in the app's fixed order — the lead sentence first, records last — however you arrange them here.")
                }

                if !availableEntries.isEmpty {
                    Section("Add a module") {
                        ForEach(availableEntries) { entry in
                            Button {
                                modules.append(ModuleInstance(entry.id))
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack {
                                        Text(entry.name)
                                            .font(SekebunTypography.rowTitle)
                                            .foregroundStyle(.primary)
                                        Spacer()
                                        Image(systemName: "plus.circle")
                                            .foregroundStyle(SekebunVisualLanguage.accent)
                                    }
                                    Text(entry.whenUseful)
                                        .font(SekebunTypography.provenance)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .accessibilityHint("Adds \(entry.name) to this dashboard")
                        }
                    }
                }

                if let first = validationErrors.first {
                    Section {
                        Label(first.description, systemImage: "exclamationmark.triangle")
                            .font(SekebunTypography.caption)
                            .foregroundStyle(SekebunVisualLanguage.signal)
                    }
                }

                if !history.isEmpty {
                    Section {
                        DisclosureGroup("Previous versions", isExpanded: $showsHistory) {
                            ForEach(history.reversed()) { revision in
                                Button {
                                    revert(to: revision)
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(revision.summary)
                                            .font(SekebunTypography.rowTitle)
                                            .foregroundStyle(.primary)
                                        Text(
                                            SekebunFormatters.day(revision.date, relativeTo: DemoClock.asOf)
                                                + " · " + revision.source.rawValue
                                                + " · \(revision.modulesSnapshot.count) modules"
                                        )
                                        .font(SekebunTypography.provenance)
                                        .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        .font(SekebunTypography.rowTitle)
                    } footer: {
                        Text("Nothing is lost when a dashboard changes. Tapping a version puts it back.")
                    }
                }
            }
            .navigationTitle("Tune dashboard")
            .navigationBarTitleDisplayMode(.inline)
            .environment(\.editMode, .constant(.active))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Confirm") { confirm() }
                        .disabled(!validationErrors.isEmpty)
                        .accessibilityIdentifier("tune-confirm")
                }
            }
            .alert("Couldn't save", isPresented: .constant(errorMessage != nil)) {
                Button("OK") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .onAppear {
            modules = DashboardSpecStore.modules(for: crop)
            goal = DashboardSpecStore.goal(for: crop)
            if let prefilledPrompt, prompt.isEmpty { prompt = prefilledPrompt }
        }
    }

    // MARK: - Diff

    /// A re-prompt is a **diff, not a rebuild**: what stays is listed quietly, and
    /// each addition carries one plain sentence saying why it earns its place.
    @ViewBuilder
    private func diffSection(_ diff: DashboardTuneCompiler.Diff) -> some View {
        Section {
            ForEach(diff.added) { instance in
                VStack(alignment: .leading, spacing: 2) {
                    Label(instance.entry?.name ?? instance.moduleID, systemImage: "plus.circle")
                        .font(SekebunTypography.rowTitle)
                        .foregroundStyle(SekebunVisualLanguage.accent)
                    if let why = diff.rationale[instance.moduleID] {
                        Text(why)
                            .font(SekebunTypography.provenance)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            ForEach(diff.removed) { instance in
                Label(instance.entry?.name ?? instance.moduleID, systemImage: "minus.circle")
                    .font(SekebunTypography.rowTitle)
                    .foregroundStyle(.secondary)
            }
            if !diff.kept.isEmpty {
                Text(
                    "Kept: " + diff.kept
                        .compactMap { $0.entry?.name }
                        .joined(separator: ", ")
                )
                .font(SekebunTypography.provenance)
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
            }
            Button("Apply this change") { applyDiff(diff) }
                .accessibilityIdentifier("tune-apply-diff")
        } header: {
            Text("Proposed change")
        } footer: {
            Text(
                diff.fellBack
                    ? "That ask did not fit the layout, so Sekebun fell back to this crop's standard screen. Everything is still editable by hand."
                    : "Nothing is applied until you tap Apply. The previous version stays in the history below."
            )
        }
    }

    private func readPrompt() {
        diff = DashboardTuneCompiler.compile(
            prompt: prompt,
            crop: crop,
            current: modules,
            currentGoal: goal
        )
    }

    private func applyDiff(_ diff: DashboardTuneCompiler.Diff) {
        modules = diff.modules
        goal = diff.goal
        source = .prompt
        self.diff = nil
        prompt = ""
    }

    private var history: [DashboardRevision] {
        DashboardSpecStore.activeSpec(for: crop)?.revisionHistory ?? []
    }

    @ViewBuilder
    private func moduleRow(_ instance: ModuleInstance) -> some View {
        if let entry = instance.entry {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name)
                    .font(SekebunTypography.rowTitle)
                Text(entry.whenUseful)
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .accessibilityElement(children: .combine)
        } else {
            Text(instance.moduleID)
                .font(SekebunTypography.rowTitle)
                .foregroundStyle(.secondary)
        }
    }

    private func confirm() {
        do {
            try DashboardSpecStore.apply(
                modules: modules,
                goal: goal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? DashboardSpecStore.defaultGoal(for: crop)
                    : goal,
                to: crop,
                source: source,
                summary: summary,
                in: modelContext
            )
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// A revision summary the owner can read later, derived from what changed.
    private var summary: String {
        let before = Set(DashboardSpecStore.modules(for: crop).map(\.moduleID))
        let after = Set(modules.map(\.moduleID))
        let added = after.subtracting(before).compactMap { ModuleCatalog.entry(forRawID: $0)?.name }
        let removed = before.subtracting(after).compactMap { ModuleCatalog.entry(forRawID: $0)?.name }
        var parts: [String] = []
        if !added.isEmpty { parts.append("Added " + added.sorted().joined(separator: ", ")) }
        if !removed.isEmpty { parts.append("Removed " + removed.sorted().joined(separator: ", ")) }
        return parts.isEmpty ? "Reordered" : parts.joined(separator: " · ")
    }

    private func revert(to revision: DashboardRevision) {
        do {
            try DashboardSpecStore.revert(to: revision, crop: crop, in: modelContext)
            modules = revision.modulesSnapshot
            goal = revision.goal
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
