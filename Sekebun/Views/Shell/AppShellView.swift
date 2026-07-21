import SwiftData
import SwiftUI

enum AppTab: Hashable {
    case today
    case kebun
    case inbox
    case chat
}

/// A deliberately feature-neutral bridge so capture and settings can be wired
/// without making the shell own either feature's presentation state.
enum ShellRequest: String, Sendable, Identifiable {
    case capture
    case sampleCapture
    case settings

    var id: String { rawValue }
}

extension Notification.Name {
    static let sekebunShellRequest = Notification.Name("com.example.sekebun.shell-request")
}

struct AppShellView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Crop.createdAt) private var crops: [Crop]
    private let previewCropType: CropType?
    @State private var selectedTab: AppTab
    @State private var presentedRequest: ShellRequest?
    @State private var confirmationToast: ConfirmationCascadeEvent?
    @State private var toastTask: Task<Void, Never>?

    init() {
        let requestedScreen = ProcessInfo.processInfo.environment["SEKEBUN_PREVIEW_SCREEN"]
        previewCropType = switch ProcessInfo.processInfo.environment["SEKEBUN_PREVIEW_CROP"] {
        case "sawit": .sawit
        case "durian": .durian
        default: nil
        }
        let initialTab: AppTab = switch requestedScreen {
        case "kebun": .kebun
        case "inbox": .inbox
        case "chat": .chat
        default: .today
        }
        _selectedTab = State(initialValue: initialTab)
    }

    @ViewBuilder
    var body: some View {
        if let previewCropType, let crop = crops.first(where: { $0.type == previewCropType }) {
            NavigationStack { CropDetailView(crop: crop) }
        } else {
            tabShell
        }
    }

    private var tabShell: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                TodayView()
                    .toolbar { ShellToolbar(scope: .today) }
            }
            .tabItem { Label("Today", systemImage: "sun.max") }
            .tag(AppTab.today)

            NavigationStack {
                KebunView()
                    .toolbar { ShellToolbar(scope: .kebun) }
            }
            .tabItem { Label("Farm", systemImage: "square.stack.3d.up") }
            .tag(AppTab.kebun)

            NavigationStack {
                InboxView()
                    .toolbar { ShellToolbar(scope: .inbox) }
            }
            .tabItem { Label("Inbox", systemImage: "tray") }
            .tag(AppTab.inbox)

            NavigationStack {
                ChatView()
                    .toolbar { ShellToolbar(scope: .chat) }
            }
            .tabItem { Label("Chat", systemImage: "bubble.left.and.bubble.right") }
            .tag(AppTab.chat)
        }
        .tint(.green)
        .sensoryFeedback(.selection, trigger: selectedTab)
        .onReceive(NotificationCenter.default.publisher(for: .sekebunShellRequest)) { notification in
            guard
                let rawValue = notification.userInfo?["request"] as? String,
                let request = ShellRequest(rawValue: rawValue)
            else { return }
            presentedRequest = request
        }
        .onReceive(NotificationCenter.default.publisher(for: .sekebunActivityConfirmed)) { notification in
            guard let event = ConfirmationCascadeCenter.event(from: notification) else { return }
            showConfirmationToast(for: event)
        }
        .overlay(alignment: .top) {
            if let message = confirmationToast?.toastMessage {
                ConfirmationToast(message: message)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                    .zIndex(2)
            }
        }
        .sheet(item: $presentedRequest) { request in
            switch request {
            case .capture:
                CaptureReviewFlow()
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            case .sampleCapture:
                CaptureReviewFlow(startWithSample: true)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            case .settings:
                NavigationStack {
                    SettingsView {
                        presentedRequest = nil
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(250))
                            presentedRequest = .sampleCapture
                        }
                    }
                }
            }
        }
        .onDisappear {
            toastTask?.cancel()
            toastTask = nil
        }
    }

    private func showConfirmationToast(for event: ConfirmationCascadeEvent) {
        guard event.toastMessage != nil else { return }
        toastTask?.cancel()
        toastTask = Task { @MainActor in
            try? await Task.sleep(for: reduceMotion ? .milliseconds(20) : .milliseconds(720))
            guard !Task.isCancelled else { return }
            if reduceMotion {
                confirmationToast = event
            } else {
                withAnimation(.easeOut(duration: 0.22)) { confirmationToast = event }
            }
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            if reduceMotion {
                confirmationToast = nil
            } else {
                withAnimation(.easeIn(duration: 0.18)) { confirmationToast = nil }
            }
        }
    }
}

private struct ConfirmationToast: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "checkmark.circle.fill")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.primary)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(.regularMaterial, in: Capsule())
            .shadow(color: .black.opacity(0.12), radius: 14, y: 6)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isStaticText)
    }
}

private struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    let onTrySample: () -> Void
    @State private var apiKey = ""
    @State private var hasStoredKey = false
    @State private var saveMessage: String?

    var body: some View {
        List {
            Section("Demo") {
                LabeledContent("Product", value: "Sekebun")
                LabeledContent("Data", value: "Synthetic fixtures")
                Button {
                    dismiss()
                    onTrySample()
                } label: {
                    Label("Try a sample report", systemImage: "doc.text.image")
                }
            }

            Section("OpenAI") {
                SecureField("sk-…", text: $apiKey)
                    .textContentType(.password)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)

                HStack {
                    Label(
                        "AI extraction: \((hasStoredKey || ExtractionService.isAPIKeyConfigured) ? "ready" : "no key")",
                        systemImage: (hasStoredKey || ExtractionService.isAPIKeyConfigured) ? "checkmark.circle.fill" : "exclamationmark.circle"
                    )
                    .foregroundStyle((hasStoredKey || ExtractionService.isAPIKeyConfigured) ? .green : .secondary)
                    Spacer()
                    Button("Save") { saveKey() }
                        .disabled(apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                if hasStoredKey {
                    Button("Remove key", role: .destructive) {
                        _ = OpenAIKeyStore.shared.delete()
                        apiKey = ""
                        hasStoredKey = false
                        saveMessage = "Key removed."
                    }
                }

                Text(saveMessage ?? "Key is stored only on this device.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Privacy") {
                Text("For a production release, route AI requests through a secure server. This local key field is for the demo build.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
        .task {
            hasStoredKey = OpenAIKeyStore.shared.load() != nil
        }
    }

    private func saveKey() {
        let didSave = OpenAIKeyStore.shared.save(apiKey)
        hasStoredKey = didSave
        saveMessage = didSave ? "Saved securely in Keychain." : "Could not save the key."
        if didSave { apiKey = "" }
    }
}

private struct ShellToolbar: ToolbarContent {
    let scope: AppTab

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button {
                post(.settings)
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
            .id("\(scope)-settings")

            Button {
                post(.capture)
            } label: {
                Label("Capture update", systemImage: "plus")
            }
            .accessibilityIdentifier("global-capture-button")
            .id("\(scope)-capture")
        }
    }

    private func post(_ request: ShellRequest) {
        NotificationCenter.default.post(
            name: .sekebunShellRequest,
            object: nil,
            userInfo: ["request": request.rawValue]
        )
    }
}

#Preview("Shell") {
    AppShellView()
}
