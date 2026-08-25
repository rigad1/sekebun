import SwiftData
import SwiftUI

enum AppTab: Hashable {
    case today
    case kebun
    case inbox
    case chat
}

enum ShellRequest: Hashable, Sendable, Identifiable {
    case capture
    case capturePrefilled(CapturePrefill)
    case captureIntent(CaptureIntent)
    case sampleCapture
    case addFarm
    case settings

    var id: Self { self }
}

struct AppShellView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.sekebunPresentationTiming) private var presentationTiming
    @AppStorage(FarmRouting.activeFarmStorageKey) private var storedActiveFarmID = ""
    @AppStorage(StoreMode.storageKey) private var storedModeRawValue = StoreMode.unchosen.rawValue
    @Query(sort: \Farm.createdAt) private var farms: [Farm]
    @Query(sort: \Crop.createdAt) private var crops: [Crop]
    @Query(sort: \ExtractionDraft.createdAt, order: .reverse) private var drafts: [ExtractionDraft]
    private let previewCropType: CropType?
    @State private var selectedTab: AppTab
    @State private var presentedRequest: ShellRequest?
    @State private var confirmationToast: ConfirmationCascadeEvent?
    @State private var toastTask: Task<Void, Never>?
    @State private var chrome = ShellChromeController()
    @AccessibilityFocusState private var receiptIsFocused: Bool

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
        if
            let previewCropType,
            let activeFarmID,
            let crop = FarmRouting.crops(activeFarmID: activeFarmID, from: crops)
                .first(where: { $0.type == previewCropType })
        {
            NavigationStack { CropDetailView(crop: crop) }
        } else if mode == .owner && farms.isEmpty {
            // No generic "select a farm" empty state in owner mode: there is
            // nothing to select yet, so the door is the promptable creation flow.
            NavigationStack {
                OwnerEmptyStateView(onAddFarm: { presentedRequest = .addFarm })
                    .toolbar { shellToolbar(scope: .today) }
            }
            .sheet(item: $presentedRequest) { sheetContent(for: $0) }
        } else {
            tabShell
        }
    }

    private var mode: StoreMode {
        StoreMode.effective(storedRawValue: storedModeRawValue, arguments: ProcessInfo.processInfo.arguments)
    }

    private var tabShell: some View {
        TabView(selection: $selectedTab) {
            Tab("Today", systemImage: "sun.max", value: AppTab.today) {
                NavigationStack {
                    TodayView(
                        activeFarmID: activeFarmID,
                        onSelectTab: { selectedTab = $0 },
                        onCapture: { prefill in
                            presentedRequest = prefill.map(ShellRequest.capturePrefilled) ?? .capture
                        }
                    )
                    .toolbar { shellToolbar(scope: .today) }
                    .toolbar(.hidden, for: .tabBar)
                }
            }

            Tab("Farm", systemImage: "leaf", value: AppTab.kebun) {
                NavigationStack {
                    KebunView(
                        activeFarmID: activeFarmID,
                        onRecord: { presentedRequest = .capturePrefilled($0) }
                    )
                    .toolbar { shellToolbar(scope: .kebun) }
                    .toolbar(.hidden, for: .tabBar)
                }
            }

            Tab("Inbox", systemImage: "tray", value: AppTab.inbox) {
                NavigationStack {
                    InboxView(activeFarmID: activeFarmID)
                        .toolbar { shellToolbar(scope: .inbox) }
                        .toolbar(.hidden, for: .tabBar)
                }
            }
            .badge(decisionCount)

            Tab("Chat", systemImage: "bubble.left.and.text.bubble.right", value: AppTab.chat) {
                NavigationStack {
                    ChatView(
                        activeFarmID: activeFarmID,
                        onAttachPhoto: { presentedRequest = .captureIntent(.photo) }
                    )
                    .toolbar { shellToolbar(scope: .chat) }
                    .toolbar(.hidden, for: .tabBar)
                }
            }
        }
        .tint(SekebunVisualLanguage.accent)
        .toolbar(.hidden, for: .tabBar)
        .toolbarBackground(.hidden, for: .tabBar)
        .environment(\.shellChrome, chrome)
        .sensoryFeedback(SekebunHaptic.detent, trigger: selectedTab)
        .sensoryFeedback(SekebunHaptic.confirmed, trigger: confirmationToast?.activityID)
        .onReceive(NotificationCenter.default.publisher(for: .sekebunActivityConfirmed)) { notification in
            guard let event = ConfirmationCascadeCenter.event(from: notification) else { return }
            showConfirmationToast(for: event)
        }
        // The receipt rises from the bottom, clear of the navigation glass and close
        // to the thumb that just confirmed it.
        .overlay(alignment: .bottom) {
            if let event = confirmationToast {
                ConfirmationReceiptBanner(event: event)
                    .padding(.horizontal, SekebunVisualLanguage.screenInset)
                    .padding(.bottom, ShellChromeMetrics.barLift(isCompact: chrome.isCompact) + 12)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
                    .accessibilityFocused($receiptIsFocused)
                    .zIndex(2)
            }
        }
        .overlay(alignment: .bottom) {
            ShellTabChrome(
                selectedTab: $selectedTab,
                inboxBadge: decisionCount,
                isCompact: chrome.isCompact,
                onRecordHarvest: { presentedRequest = .captureIntent(.harvest) },
                onRecordExpense: { presentedRequest = .captureIntent(.expense) },
                onRecordPhoto: { presentedRequest = .captureIntent(.photo) }
            )
            .zIndex(1)
        }
        .onChange(of: selectedTab) {
            chrome.isCompact = false
        }
        .sheet(item: $presentedRequest) { sheetContent(for: $0) }
        .onDisappear {
            toastTask?.cancel()
            toastTask = nil
            receiptIsFocused = false
        }
        .onChange(of: activeFarmID) {
            toastTask?.cancel()
            toastTask = nil
            confirmationToast = nil
            receiptIsFocused = false
        }
    }

    private var activeFarmID: UUID? {
        FarmRouting.activeFarmID(storedValue: storedActiveFarmID, farms: farms)
    }

    /// Shared by both the ordinary tab shell and the owner-mode empty state, so
    /// "Add farm" and "Settings" behave identically no matter which one presented it.
    @ViewBuilder
    private func sheetContent(for request: ShellRequest) -> some View {
        switch request {
        case .capture:
            CaptureReviewFlow(activeFarmID: activeFarmID)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        case .capturePrefilled(let prefill):
            CaptureReviewFlow(activeFarmID: activeFarmID, prefill: prefill)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        case .captureIntent(let intent):
            CaptureReviewFlow(
                activeFarmID: activeFarmID,
                hintActivityType: intent.activityType
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        case .sampleCapture:
            CaptureReviewFlow(activeFarmID: activeFarmID, startWithSample: true)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        case .addFarm:
            AddFarmFlow { farmID in
                storedActiveFarmID = farmID.uuidString
                selectedTab = .kebun
            }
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

    /// The tab badge counts only what the owner must personally decide.
    private var decisionCount: Int {
        FarmRouting.inboxDrafts(activeFarmID: activeFarmID, from: drafts, crops: crops)
            .filter { InboxPresentationPolicy.presentationGroup(for: $0.status) == .decision }
            .count
    }

    @ToolbarContentBuilder
    private func shellToolbar(scope: AppTab) -> some ToolbarContent {
        ShellToolbar(
            scope: scope,
            farms: farms,
            activeFarmID: activeFarmID,
            onSelectFarm: { farmID in
                storedActiveFarmID = farmID?.uuidString ?? ""
            },
            onRequest: { presentedRequest = $0 }
        )
    }

    private func showConfirmationToast(for event: ConfirmationCascadeEvent) {
        guard event.belongs(to: activeFarmID) else { return }
        toastTask?.cancel()
        receiptIsFocused = false
        toastTask = Task { @MainActor in
            try? await Task.sleep(
                for: reduceMotion ? .milliseconds(20) : presentationTiming.receiptRevealDelay
            )
            guard !Task.isCancelled, event.belongs(to: activeFarmID) else { return }
            if reduceMotion {
                confirmationToast = event
            } else {
                withAnimation(.easeOut(duration: 0.22)) { confirmationToast = event }
            }
            if event.origin == .capture {
                await Task.yield()
                guard !Task.isCancelled, event.belongs(to: activeFarmID) else { return }
                receiptIsFocused = true
            }
            try? await Task.sleep(for: presentationTiming.receiptVisibleDuration)
            guard !Task.isCancelled else { return }
            guard event.belongs(to: activeFarmID) else {
                confirmationToast = nil
                receiptIsFocused = false
                return
            }
            receiptIsFocused = false
            if reduceMotion {
                confirmationToast = nil
            } else {
                withAnimation(.easeIn(duration: 0.18)) { confirmationToast = nil }
            }
        }
    }
}

/// The signature moment.
///
/// Everywhere else the app is deliberately still. Here a message from someone else has
/// just become a record the owner owns, and that deserves a gesture rather than a
/// notification: the seal presses on, the destination reads underneath it, and the
/// whole thing is gone in four seconds. The event carries the amount, so the receipt
/// can show the figure that just entered the ledger.
private struct ConfirmationReceiptBanner: View {
    let event: ConfirmationCascadeEvent

    var body: some View {
        HStack(spacing: 12) {
            SekebunSeal(size: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text(headline)
                    .font(SekebunTypography.rowTitleStrong)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(destination)
                    .font(SekebunTypography.provenance)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            if let amount = event.amount, amount > 0 {
                SekebunMoneyText(
                    amount: amount,
                    font: SekebunTypography.metricCompact,
                    markFont: SekebunTypography.provenance,
                    tint: .primary
                )
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: 520, minHeight: SekebunVisualLanguage.minimumTapTarget)
        .sekebunGlass(
            in: RoundedRectangle(cornerRadius: SekebunVisualLanguage.cardCorner, style: .continuous),
            interactive: false
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(event.receiptMessage)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityIdentifier("confirmation-receipt")
    }

    private var headline: String {
        "\(event.activityType.displayName) recorded"
    }

    private var destination: String {
        event.cropID == nil ? "\(event.farmName) · farm-wide" : "\(event.cropName) · \(event.farmName)"
    }
}

// MARK: - Shell chrome

/// One line of chrome.
///
/// The farm name *is* the switcher, so the monogram disappears: a KK badge sitting
/// directly above the words "Kebun Keluarga" was the same fact twice, and the floating
/// capsule it lived in cost a quarter of the first screen before any information.
private struct ShellToolbar: ToolbarContent {
    let scope: AppTab
    let farms: [Farm]
    let activeFarmID: UUID?
    let onSelectFarm: (UUID?) -> Void
    let onRequest: (ShellRequest) -> Void

    @ToolbarContentBuilder
    var body: some ToolbarContent {
        if showsFarmSwitcher {
            ToolbarItem(placement: .topBarLeading) {
                farmMenu.id("\(scope)-farm")
            }
        }
    }

    /// Farm identity belongs on Today and Farm. Inbox and Chat keep a switcher only
    /// when nothing is selected, because there is otherwise no way onto a farm.
    private var showsFarmSwitcher: Bool {
        switch scope {
        case .today, .kebun: true
        case .inbox, .chat: activeFarmID == nil
        }
    }

    private var farmMenu: some View {
        Menu {
            Section("Farm") {
                ForEach(sortedFarms) { farm in
                    Button {
                        onSelectFarm(farm.id)
                    } label: {
                        Label(
                            farm.displayName,
                            systemImage: activeFarmID == farm.id ? "checkmark" : "square.stack.3d.up"
                        )
                    }
                }

                Button {
                    onSelectFarm(nil)
                } label: {
                    Label("No active farm", systemImage: activeFarmID == nil ? "checkmark" : "circle")
                }
            }

            Button {
                onRequest(.addFarm)
            } label: {
                Label("Add farm", systemImage: "plus.circle")
            }

            Button {
                onRequest(.settings)
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
        } label: {
            HStack(spacing: 3) {
                Text(activeFarm?.displayName ?? "Select farm")
                    .font(SekebunTypography.rowTitleStrong)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
            }
        }
        .tint(.primary)
        .accessibilityLabel(activeFarm.map { "Active farm, \($0.displayName)" } ?? "Select farm")
        .accessibilityIdentifier("active-farm-selector")
    }

    private var activeFarm: Farm? {
        FarmRouting.farm(activeFarmID: activeFarmID, from: farms)
    }

    private var sortedFarms: [Farm] {
        farms.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }
}

// MARK: - Settings

private struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let onTrySample: () -> Void
    @State private var apiKey = ""
    @State private var hasStoredKey = false
    @State private var saveMessage: String?
    @AppStorage(StoreMode.storageKey) private var storedModeRawValue = StoreMode.unchosen.rawValue
    @State private var isConfirmingOwnerSwitch = false
    @State private var switchErrorMessage: String?
    @Query private var allFarms: [Farm]
    @Query private var allCrops: [Crop]
    @Query private var allActivities: [Activity]

    // Matches AppShellView's own `mode`: `--ui-testing` must read as demo here too,
    // or the automated demo-flow UI tests would find the "Try a sample report" and
    // "Data: Synthetic fixtures" rows missing under an unpersisted `.unchosen` mode.
    private var mode: StoreMode {
        StoreMode.effective(storedRawValue: storedModeRawValue, arguments: ProcessInfo.processInfo.arguments)
    }

    var body: some View {
        List {
            if mode == .demo {
                Section("Demo") {
                    HStack(spacing: 12) {
                        SekebunBrandIcon(size: 42)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Sekebun")
                                .font(.headline)
                            Text("Farm evidence into clear decisions")
                                .font(SekebunTypography.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    LabeledContent("Data", value: "Synthetic fixtures")
                    Button {
                        dismiss()
                        onTrySample()
                    } label: {
                        Label("Try a sample report", systemImage: "doc.text.image")
                    }
                }
            }

            // Design rule 4 (Slice B): demo can leave for owner mode, destructively
            // and with explicit confirmation naming what is deleted. Owner mode never
            // offers a way back to demo — reinstalling is the only path, on purpose.
            Section("Mode") {
                switch mode {
                case .demo:
                    LabeledContent("Store", value: "Demo")
                    Button(role: .destructive) {
                        isConfirmingOwnerSwitch = true
                    } label: {
                        Label("Switch to owner mode", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .accessibilityIdentifier("settings-switch-to-owner")
                case .owner:
                    LabeledContent("Store", value: "Owner")
                    Text("Owner mode does not switch back to demo. Reinstall the app to see demo data again.")
                        .font(SekebunTypography.caption)
                        .foregroundStyle(.secondary)
                case .unchosen:
                    EmptyView()
                }
                if let switchErrorMessage {
                    Text(switchErrorMessage)
                        .font(SekebunTypography.caption)
                        .foregroundStyle(SekebunVisualLanguage.signal)
                }
            }

            Section("OpenAI") {
                SecureField("sk-…", text: $apiKey)
                    .textContentType(.password)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)

                HStack {
                    Label(
                        "AI extraction: \(isKeyReady ? "ready" : "no key")",
                        systemImage: isKeyReady ? "checkmark.circle.fill" : "exclamationmark.circle"
                    )
                    .foregroundStyle(isKeyReady ? SekebunVisualLanguage.accent : .secondary)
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
                    .font(SekebunTypography.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Privacy") {
                Text("For a production release, route AI requests through a secure server. This local key field is for the demo build.")
                    .font(SekebunTypography.body)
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
        .confirmationDialog(
            "Delete demo data and switch to owner mode?",
            isPresented: $isConfirmingOwnerSwitch,
            titleVisibility: .visible
        ) {
            Button("Delete demo data and switch", role: .destructive) { switchToOwnerMode() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(destructiveSwitchSummary)
        }
    }

    private var isKeyReady: Bool {
        hasStoredKey || ExtractionService.isAPIKeyConfigured
    }

    private func saveKey() {
        let didSave = OpenAIKeyStore.shared.save(apiKey)
        hasStoredKey = didSave
        saveMessage = didSave ? "Saved securely in Keychain." : "Could not save the key."
        if didSave { apiKey = "" }
    }

    /// Names exactly what the destructive switch removes, per Design rule 4.
    private var destructiveSwitchSummary: String {
        let farmCount = allFarms.filter(\.isSynthetic).count
        let cropCount = allCrops.filter(\.isSynthetic).count
        let activityCount = allActivities.filter(\.isSynthetic).count
        return "This permanently deletes \(farmCount) demo farm(s), \(cropCount) demo crop(s), and "
            + "\(activityCount) demo record(s), along with their source evidence. This cannot be undone."
    }

    private func switchToOwnerMode() {
        do {
            try DemoDataEraser.eraseAll(in: modelContext)
            storedModeRawValue = StoreMode.owner.rawValue
            dismiss()
        } catch {
            switchErrorMessage = "Could not switch to owner mode: \(error.localizedDescription)"
        }
    }
}

#Preview("Shell") {
    AppShellView()
}
