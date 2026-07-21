import SwiftData
import SwiftUI

@main
struct SekebunApp: App {
    private let modelContainer: ModelContainer

    init() {
        do {
            let schema = Schema(SekebunSchemaV1.models)
            modelContainer = try ModelContainer(for: schema)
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

    private let arguments = ProcessInfo.processInfo.arguments

    var body: some View {
        Group {
            if arguments.contains("--cp0-dashboard") {
                CP0DashboardPreviewView()
            } else if arguments.contains("--cp0-review") {
                CP0ReviewPreviewView()
            } else {
                AppShellView()
            }
        }
        .task {
            guard !arguments.contains("--skip-seed") else { return }
            try? CP1Fixtures.seedIfNeeded(in: modelContext)
            await SharedInboxImporter.importPending(in: modelContext)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, !arguments.contains("--skip-seed") else { return }
            Task { await SharedInboxImporter.importPending(in: modelContext) }
        }
    }
}
