import SwiftData
import SwiftUI

/// Ask questions about the farm; answers are grounded ONLY in confirmed records
/// via FarmChatContext. "What needs attention?" is answered locally from the
/// rules engine with no network call — instant and offline-safe.
struct ChatView: View {
    @Query(sort: \Farm.createdAt) private var farms: [Farm]
    @Query(sort: \Crop.createdAt) private var crops: [Crop]
    @Query(sort: \Activity.date, order: .reverse) private var activities: [Activity]

    @State private var messages: [ChatMessage] = []
    @State private var inputText = ""
    @State private var isThinking = false
    @FocusState private var inputFocused: Bool

    private static let suggestions = [
        "How is durian doing?",
        "What did oil palm earn this month?",
        "What needs attention?"
    ]

    private var asOf: Date { max(CP1Fixtures.asOfDate, Date()) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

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
                }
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

            suggestionChips
            inputBar
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.impact(weight: .light), trigger: messages.count)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Chat")
                .font(.title.weight(.bold))
            Text("Answers come from your confirmed farm records")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("Ask about your farm")
                .font(.subheadline.weight(.semibold))
            Text("Try a question below — Sekebun reads your last two months of records to answer.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 64)
    }

    private var suggestionChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Self.suggestions, id: \.self) { suggestion in
                    Button {
                        send(suggestion)
                    } label: {
                        Text(suggestion)
                            .font(.footnote.weight(.medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color(uiColor: .secondarySystemBackground), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(isThinking)
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 6)
    }

    private var inputBar: some View {
        HStack(spacing: 10) {
            TextField("Ask about your farm…", text: $inputText, axis: .vertical)
                .lineLimit(1...4)
                .font(.subheadline)
                .focused($inputFocused)
                .submitLabel(.send)
                .onSubmit { send(inputText) }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            Button {
                send(inputText)
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.title2)
                    .foregroundStyle(canSend ? Color.green : Color.secondary)
            }
            .disabled(!canSend)
            .accessibilityLabel("Send")
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 10)
    }

    private var canSend: Bool {
        !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isThinking
    }

    // MARK: - Sending

    private func send(_ raw: String) {
        let question = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isThinking else { return }
        messages.append(ChatMessage(role: .user, text: question))
        inputText = ""

        if isAttentionQuestion(question) {
            messages.append(ChatMessage(role: .assistant, text: localAttentionAnswer(), origin: .localRules))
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
            farm: farms.first,
            crops: crops,
            activities: activities,
            asOf: asOf
        )
        isThinking = true
        Task {
            defer { isThinking = false }
            do {
                let answer = try await FarmChatAPI.answer(question: question, farmContext: farmContext, apiKey: apiKey)
                messages.append(ChatMessage(role: .assistant, text: answer))
            } catch {
                messages.append(ChatMessage(
                    role: .assistant,
                    text: "Couldn't reach the model — check the connection and try again.",
                    origin: .failure
                ))
            }
        }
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
}

// MARK: - Messages

struct ChatMessage: Identifiable, Equatable {
    enum Role: Equatable { case user, assistant }
    enum Origin: Equatable { case model, localRules, failure }

    let id = UUID()
    let role: Role
    let text: String
    var origin: Origin = .model
}

private struct ChatBubble: View {
    let message: ChatMessage

    var body: some View {
        VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 3) {
            Text(message.text)
                .font(.subheadline)
                .padding(.horizontal, 13)
                .padding(.vertical, 9)
                .background(bubbleBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .frame(maxWidth: 300, alignment: message.role == .user ? .trailing : .leading)
                .textSelection(.enabled)

            if message.role == .assistant {
                Text(caption)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)
        .accessibilityElement(children: .combine)
    }

    private var bubbleBackground: Color {
        message.role == .user
            ? Color.green.opacity(0.22)
            : Color(uiColor: .secondarySystemBackground)
    }

    private var caption: String {
        switch message.origin {
        case .model: "AI · from your farm records"
        case .localRules: "From your farm records"
        case .failure: "Not answered"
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
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(280))
                phase = (phase + 1) % 3
            }
        }
        .accessibilityLabel("Thinking")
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
