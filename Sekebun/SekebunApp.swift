import SwiftData
import SwiftUI

@main
struct SekebunApp: App {
    private let modelContainer: ModelContainer

    init() {
        do {
            let schema = Schema(SekebunSchema.current)
            if ProcessInfo.processInfo.arguments.contains("--ui-testing") {
                modelContainer = try ModelContainer(
                    for: schema,
                    configurations: ModelConfiguration(isStoredInMemoryOnly: true)
                )
            } else {
                modelContainer = try ModelContainer(for: schema)
            }
        } catch {
            fatalError("Unable to create Sekebun data store: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            LaunchRouterView()
        }
        .modelContainer(modelContainer)
    }
}

private struct LaunchRouterView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(FarmRouting.activeFarmStorageKey) private var storedActiveFarmID = ""
    @AppStorage(StoreMode.storageKey) private var storedModeRawValue = StoreMode.unchosen.rawValue

    private let arguments = ProcessInfo.processInfo.arguments

    private var mode: StoreMode {
        StoreMode.effective(storedRawValue: storedModeRawValue, arguments: arguments)
    }

    var body: some View {
        Group {
            if arguments.contains("--cp0-dashboard") {
                CP0DashboardPreviewView()
            } else if arguments.contains("--cp0-review") {
                CP0ReviewPreviewView()
            } else if mode == .unchosen {
                // First launch. Show the choice; seed nothing until it is made.
                StoreModeChoiceView { chosen in
                    storedModeRawValue = chosen.rawValue
                }
            } else {
                AppShellView()
            }
        }
        .environment(\.sekebunPresentationTiming, .forLaunch(arguments: arguments))
        // Keyed on mode so choosing demo for the first time seeds immediately,
        // without waiting for the next app launch to notice the new value.
        .task(id: mode) {
            guard !arguments.contains("--skip-seed") else { return }
            if StoreMode.shouldSeedDemoFixtures(storedRawValue: storedModeRawValue, arguments: arguments) {
                try? CP1Fixtures.seedIfNeeded(in: modelContext)
            }
            await SharedInboxImporter.importPending(
                in: modelContext,
                activeFarmID: FarmRouting.storedActiveFarmID(from: storedActiveFarmID)
            )
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, !arguments.contains("--skip-seed") else { return }
            Task {
                await SharedInboxImporter.importPending(
                    in: modelContext,
                    activeFarmID: FarmRouting.storedActiveFarmID(from: storedActiveFarmID)
                )
            }
        }
    }
}
