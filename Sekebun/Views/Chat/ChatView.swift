import SwiftData
import SwiftUI

/// Ask questions about the farm; answers are grounded ONLY in confirmed records
/// via FarmChatContext. "What needs attention?" is answered locally from the
/// rules engine with no network call — instant and offline-safe.
struct ChatView: View {
    @Query(sort: \Farm.createdAt) private var allFarms: [Farm]
    @Query(sort: \Crop.createdAt) private var allCrops: [Crop]
    @Query(sort: \Activity.date, order: .reverse) private var allActivities: [Activity]

    let activeFarmID: UUID?
    var onAttachPhoto: () -> Void

    init(activeFarmID: UUID?, onAttachPhoto: @escaping () -> Void = {}) {
        self.activeFarmID = activeFarmID
        self.onAttachPhoto = onAttachPhoto
        _allFarms = Query(
            filter: FarmRouting.farmPredicate(activeFarmID: activeFarmID),
            sort: \Farm.createdAt
        )
        _allCrops = Query(
            filter: FarmRouting.cropPredicate(activeFarmID: activeFarmID),
            sort: \Crop.createdAt
        )
        _allActivities = Query(
            filter: FarmRouting.activityPredicate(activeFarmID: activeFarmID),
            sort: \Activity.date,
            order: .reverse
        )
    }

    private var farm: Farm? { FarmRouting.farm(activeFarmID: activeFarmID, from: allFarms) }
    private var crops: [Crop] { FarmRouting.crops(activeFarmID: activeFarmID, from: allCrops) }
    private var activities: [Activity] {
        FarmRouting.activities(activeFarmID: activeFarmID, from: allActivities, crops: allCrops)
    }

    @State private var messages: [ChatMessage] = []
    @State private var archivedThreads: [[ChatMessage]] = []
    @State private var showsHistory = false
    @State private var inputText = ""
    @State private var isThinking = false
    @State private var answerTask: Task<Void, Never>?
    @State private var answerRequestID: UUID?
    @FocusState private var inputFocused: Bool
    @Environment(\.shellChrome) private var chrome

    private static let suggestions = [
        "How is durian doing?",
        "What did oil palm earn this month?",
        "What needs attention?"
    ]

    private var asOf: Date { max(CP1Fixtures.asOfDate, Date()) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        if messages.isEmpty && !isThinking {
                            emptyState
                        }
                        ForEach(messages) { message in
                            ChatBubble(message: message)
                                .id(message.id)
                        }
                        if isThinking {
                            ThinkingBubble().id("thinking")
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .padding(.bottom, 12)
                }
                .sekebunChromeScroll()
                .onChange(of: messages.count) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo(messages.last?.id, anchor: .bottom)
                    }
                }
                .onChange(of: isThinking) {
                    if isThinking {
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo("thinking", anchor: .bottom)
                        }
                    }
                }
            }
        }
        .background(SekebunVisualLanguage.canvas)
        .navigationTitle("Chat")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if farm != nil {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showsHistory = true
                    } label: {
                        Image(systemName: "clock.arrow.circlepath")
                    }
                    .accessibilityLabel("History")
                    .accessibilityIdentifier("chat-history-button")
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: ShellChromeMetrics.composerGap) {
            composer
                .padding(.horizontal, 16)
                .padding(.bottom, 4)
        }
        .safeAreaPadding(.bottom, ShellChromeMetrics.barLift(isCompact: chrome?.isCompact ?? false))
        .sheet(isPresented: $showsHistory) {
            ChatHistorySheet(
                current: messages,
                archived: archivedThreads,
                onSelect: { question in
                    showsHistory = false
                    send(question)
                }
            )
        }
        .sensoryFeedback(.impact(weight: .light), trigger: messages.count)
        .onChange(of: activeFarmID) {
            resetConversationForFarmChange()
        }
    }

    /// Composer-first empty state: one farm sentence, no suggestion list, no brand mark.
    private var emptyState: some View {
        VStack(spacing: 10) {
            Text(openingSentence)
                .font(SekebunTypography.screenTitle)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(farm == nil ? "Choose a farm from Today or Farm." : "Answers from confirmed records")
                .font(SekebunTypography.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 360)
        .padding(.top, 24)
        .padding(.horizontal, 12)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("chat-empty-state")
    }

    private var openingSentence: String {
        guard farm != nil else { return "Select a farm" }
        let items = RulesEngine.needsAttention(activities: activities, crops: crops, asOf: asOf)
        let actions = AttentionPresentation.actions(items: items, activities: activities, asOf: asOf)
        guard let lead = actions.first else {
            return "Ask about the farm."
        }
        if lead.payment != nil {
            let place = crops.first(where: { $0.id == lead.cropID })?.displayBlockLabel ?? lead.cropName
            if let saleDate = lead.payment?.saleDate {
                let month = SekebunFormatters.monthName.string(from: saleDate)
                return "\(place) is still unpaid.\nWant the \(month) sale?"
            }
            return "\(place) is still unpaid.\nWant the latest sale?"
        }
        return lead.title
    }

    /// Floating glass pill: attach, field, send. Brand green is not painted onto it.
    private var composer: some View {
        HStack(spacing: 8) {
            Menu {
                ForEach(Self.suggestions, id: \.self) { suggestion in
                    Button(suggestion) { send(suggestion) }
                        .disabled(isThinking || farm == nil)
                }
                Button("Photo", systemImage: "camera") {
                    onAttachPhoto()
                }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 34, height: 34)
                    .contentShape(Circle())
            }
            .accessibilityLabel("Add")
            .accessibilityIdentifier("chat-attach-button")
            .disabled(farm == nil)

            TextField("Ask the farm", text: $inputText, axis: .vertical)
                .lineLimit(1...4)
                .font(SekebunTypography.body)
                .focused($inputFocused)
                .submitLabel(.send)
                .onSubmit { send(inputText) }
                .disabled(farm == nil)
                .accessibilityIdentifier("chat-input")

            Button {
                send(inputText)
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(canSend ? Color.primary : Color.secondary.opacity(0.45))
                    .frame(width: 34, height: 34)
                    .contentShape(Circle())
            }
            .disabled(!canSend)
            .accessibilityLabel("Send")
            .accessibilityIdentifier("chat-send-button")
        }
        .padding(.leading, 8)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .sekebunGlass(in: Capsule(style: .continuous), interactive: false)
        .contentShape(Capsule())
    }

    private var canSend: Bool {
        farm != nil &&
            !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !isThinking
    }

    // MARK: - Sending

    private func send(_ raw: String) {
        let question = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let farm, !question.isEmpty, !isThinking else { return }
        messages.append(ChatMessage(role: .user, text: question))
        inputText = ""

        if isAttentionQuestion(question) {
            messages.append(ChatMessage(
                role: .assistant,
                text: localAttentionAnswer(),
                origin: .localRules,
                sourceSummary: "From your farm records · \(attentionContextActivities.count) records · on device",
                supportingRecords: supportingRecordLabels(from: attentionContextActivities)
            ))
            return
        }

        guard let apiKey = FarmChatAPI.apiKey else {
            messages.append(ChatMessage(
                role: .assistant,
                text: "Add your OpenAI key in Settings to chat about your records. \"What needs attention?\" works without one.",
                origin: .failure
            ))
            return
        }

        let farmContext = FarmChatContext.build(
            farm: farm,
            crops: crops,
            activities: activities,
            asOf: asOf
        )
        let requestFarmID = farm.id
        let requestID = UUID()
        answerRequestID = requestID
        isThinking = true
        answerTask = Task { @MainActor in
            defer {
                if answerRequestID == requestID {
                    answerTask = nil
                    answerRequestID = nil
                    isThinking = false
                }
            }
            do {
                let answer = try await FarmChatAPI.answer(question: question, farmContext: farmContext, apiKey: apiKey)
                guard requestIsCurrent(requestID: requestID, farmID: requestFarmID) else { return }
                messages.append(ChatMessage(
                    role: .assistant,
                    text: answer,
                    sourceSummary: "From your farm records · \(chatContextActivities.count) records · AI",
                    supportingRecords: supportingRecordLabels(from: chatContextActivities)
                ))
            } catch {
                guard requestIsCurrent(requestID: requestID, farmID: requestFarmID) else { return }
                messages.append(ChatMessage(
                    role: .assistant,
                    text: "Couldn't reach the model — check the connection and try again.",
                    origin: .failure
                ))
            }
        }
    }

    private func requestIsCurrent(requestID: UUID, farmID: UUID) -> Bool {
        !Task.isCancelled && answerRequestID == requestID && activeFarmID == farmID
    }

    private func resetConversationForFarmChange() {
        if !messages.isEmpty {
            archivedThreads.insert(messages, at: 0)
        }
        answerTask?.cancel()
        answerTask = nil
        answerRequestID = nil
        messages.removeAll()
        inputText = ""
        isThinking = false
        inputFocused = false
    }

    private func isAttentionQuestion(_ question: String) -> Bool {
        let lower = question.lowercased()
        return lower.contains("attention") || lower.contains("needs doing") || lower.contains("to do today")
    }

    private func localAttentionAnswer() -> String {
        let items = RulesEngine.needsAttention(activities: activities, crops: crops, asOf: asOf)
        guard !items.isEmpty else {
            return "Nothing needs attention right now — every crop has fresh, confirmed records."
        }
        let bullets = items.enumerated().map { index, item in
            "\(index + 1). \(item.cropName): \(item.title). \(item.detail)"
        }
        return "\(items.count) thing\(items.count == 1 ? "" : "s") need\(items.count == 1 ? "s" : "") attention:\n"
            + bullets.joined(separator: "\n")
    }

    private var attentionContextActivities: [Activity] {
        activities.filter { $0.date <= asOf }
    }

    private var chatContextActivities: [Activity] {
        let cutoff = FarmAnalytics.localCalendar.date(byAdding: .day, value: -60, to: asOf) ?? asOf
        return Array(
            activities
                .filter { $0.date >= cutoff && $0.date <= asOf }
                .sorted { $0.date > $1.date }
                .prefix(80)
        )
    }

    private func supportingRecordLabels(from records: [Activity], limit: Int = 3) -> [String] {
        records.prefix(limit).map { activity in
            let crop = crops.first(where: { $0.id == activity.cropID })?.name ?? "Farm"
            return "\(SekebunFormatters.shortDate.string(from: activity.date)) · \(crop) · \(activity.activityType.displayName)"
        }
    }
}

// MARK: - Messages

struct ChatMessage: Identifiable, Equatable {
    enum Role: Equatable { case user, assistant }
    enum Origin: Equatable { case model, localRules, failure }

    let id = UUID()
    let role: Role
    let text: String
    var origin: Origin = .model
    var sourceSummary: String? = nil
    var supportingRecords: [String] = []
}

/// The owner's question reads as a message; the answer reads as an annotation on
/// the ledger. Dropping the assistant bubble buys back the width that dense,
/// number-heavy answers need, and keeps the reply visually part of the record trail.
private struct ChatBubble: View {
    let message: ChatMessage
    @State private var showsRecords = false

    var body: some View {
        Group {
            if message.role == .user {
                Text(message.text)
                    .font(SekebunTypography.body)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .background(
                        SekebunVisualLanguage.surface,
                        in: RoundedRectangle(cornerRadius: SekebunVisualLanguage.cardCorner, style: .continuous)
                    )
                    .frame(maxWidth: 300, alignment: .trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .textSelection(.enabled)
            } else {
                assistantMessage
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var assistantMessage: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(message.text)
                .font(SekebunTypography.body)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .sekebunPanel()

            if message.origin != .failure {
                Button {
                    guard !message.supportingRecords.isEmpty else { return }
                    withAnimation(.easeOut(duration: 0.18)) { showsRecords.toggle() }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(SekebunVisualLanguage.accent)
                        Text(provenance)
                            .font(SekebunTypography.provenance)
                            .foregroundStyle(.secondary)
                        if !message.supportingRecords.isEmpty {
                            Image(systemName: showsRecords ? "chevron.up" : "chevron.down")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .padding(.leading, 2)
                }
                .buttonStyle(.plain)
                .disabled(message.supportingRecords.isEmpty)
                .accessibilityIdentifier("chat-provenance")

                if showsRecords {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(message.supportingRecords, id: \.self) { record in
                            Text(record)
                                .font(SekebunTypography.provenance.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.leading, 2)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// One provenance line replaces the caption plus the separate context expander.
    private var provenance: String {
        if let summary = message.sourceSummary { return summary }
        return switch message.origin {
        case .model: "From your farm records"
        case .localRules: "From your farm records \u{00B7} on device"
        case .failure: "Couldn\u{2019}t answer"
        }
    }
}

private struct ThinkingBubble: View {
    @State private var phase = 0

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(.secondary)
                    .frame(width: 6, height: 6)
                    .opacity(phase == index ? 1 : 0.35)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .background(
            SekebunVisualLanguage.surface,
            in: RoundedRectangle(cornerRadius: SekebunVisualLanguage.cardCorner, style: .continuous)
        )
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(280))
                phase = (phase + 1) % 3
            }
        }
        .accessibilityLabel("Thinking")
    }
}

private struct ChatHistorySheet: View {
    @Environment(\.dismiss) private var dismiss
    let current: [ChatMessage]
    let archived: [[ChatMessage]]
    let onSelect: (String) -> Void

    private var questions: [String] {
        let live = current.filter { $0.role == .user }.map(\.text)
        let past = archived.flatMap { $0.filter { $0.role == .user }.map(\.text) }
        return live + past
    }

    var body: some View {
        NavigationStack {
            List {
                if questions.isEmpty {
                    Text("No earlier questions")
                        .font(SekebunTypography.body)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(questions.enumerated()), id: \.offset) { _, question in
                        Button(question) { onSelect(question) }
                            .font(SekebunTypography.body)
                    }
                }
            }
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - API

enum FarmChatAPI {
    static let model = "gpt-5.6"

    static var apiKey: String? {
        if let key = OpenAIKeyStore.shared.load() { return key }
        guard let value = Bundle.main.object(forInfoDictionaryKey: "OPENAI_API_KEY") as? String else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains("$(") else { return nil }
        return trimmed
    }

    static func answer(question: String, farmContext: String, apiKey: String) async throws -> String {
        let prompt = """
        You are Sekebun's assistant for a family farm in Demo Region. Answer the \
        owner's question using ONLY the farm records below. Quote dates and Rp amounts \
        from the records. If the records don't contain the answer, say so plainly. \
        Be direct and warm. Maximum 120 words. Plain text only, no markdown.

        \(farmContext)

        OWNER'S QUESTION: \(question)
        """

        let body: [String: Any] = [
            "model": model,
            "store": false,
            "max_output_tokens": 400,
            "input": [["role": "user", "content": [["type": "input_text", "text": prompt]]]]
        ]

        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/responses")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 45
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }

        let envelope = try JSONDecoder().decode(ChatResponsesEnvelope.self, from: data)
        let text = envelope.output
            .compactMap(\.content)
            .flatMap { $0 }
            .first { $0.type == "output_text" }?
            .text
        guard let text, !text.isEmpty else { throw URLError(.cannotParseResponse) }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private struct ChatResponsesEnvelope: Decodable {
    struct Output: Decodable { let content: [Content]? }
    struct Content: Decodable { let type: String; let text: String? }
    let output: [Output]
}
