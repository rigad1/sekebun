import Observation
import SwiftUI

/// Metrics for the floating tab pill and the detached Record circle.
///
/// Content views lift their last rows and the Chat composer by `barLift` so nothing
/// sits under the chrome. The chrome itself overlays the canvas, which is how the
/// iOS 26 tab bar reads: glass over content, not a second stacked toolbar.
enum ShellChromeMetrics {
    static let pillHeight: CGFloat = 62
    static let compactPillHeight: CGFloat = 48
    static let recordSize: CGFloat = 56
    static let compactRecordSize: CGFloat = 48
    static let horizontalInset: CGFloat = 16
    static let bottomGap: CGFloat = 8
    static let composerGap: CGFloat = 10

    /// Space the overlay occupies above the home indicator.
    static func barLift(isCompact: Bool) -> CGFloat {
        (isCompact ? compactPillHeight : pillHeight) + bottomGap + 6
    }
}

/// Shared scroll-compaction for the floating chrome.
@Observable
final class ShellChromeController {
    var isCompact = false

    func reportOffset(_ y: CGFloat) {
        let next = y > 28
        if next != isCompact {
            isCompact = next
        }
    }
}

private struct ShellChromeControllerKey: EnvironmentKey {
    static let defaultValue: ShellChromeController? = nil
}

extension EnvironmentValues {
    var shellChrome: ShellChromeController? {
        get { self[ShellChromeControllerKey.self] }
        set { self[ShellChromeControllerKey.self] = newValue }
    }
}

extension View {
    /// Reports this scroll view's offset so the floating pill can shrink.
    func sekebunChromeScroll() -> some View {
        modifier(ShellChromeScrollModifier())
    }
}

private struct ShellChromeScrollModifier: ViewModifier {
    @Environment(\.shellChrome) private var chrome
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y }) { _, y in
            if reduceMotion {
                chrome?.isCompact = false
            } else {
                chrome?.reportOffset(y)
            }
        }
    }
}

/// The four-tab glass pill plus the detached Record circle.
///
/// Copied from the Chat empty mock: a compact floating capsule, not a full-width
/// system tab bar, with Record sitting on the thumb arc to its right.
struct ShellTabChrome: View {
    @Binding var selectedTab: AppTab
    var inboxBadge: Int
    var isCompact: Bool
    var onRecordHarvest: () -> Void
    var onRecordExpense: () -> Void
    var onRecordPhoto: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            tabPill
            recordButton
        }
        .padding(.horizontal, ShellChromeMetrics.horizontalInset)
        .padding(.bottom, ShellChromeMetrics.bottomGap)
        .animation(reduceMotion ? nil : .smooth(duration: 0.28), value: isCompact)
        .accessibilityElement(children: .contain)
    }

    private var tabPill: some View {
        HStack(spacing: 0) {
            tab(.today, title: "Today", systemImage: "sun.max")
            tab(.kebun, title: "Farm", systemImage: "leaf")
            tab(.inbox, title: "Inbox", systemImage: "tray", badge: inboxBadge)
            tab(.chat, title: "Chat", systemImage: "bubble.left.and.text.bubble.right")
        }
        .padding(.horizontal, isCompact ? 10 : 8)
        .padding(.vertical, isCompact ? 8 : 8)
        .frame(height: isCompact ? ShellChromeMetrics.compactPillHeight : ShellChromeMetrics.pillHeight)
        .sekebunGlass(in: Capsule(style: .continuous), interactive: false)
        .contentShape(Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("shell-tab-pill")
    }

    private func tab(
        _ tab: AppTab,
        title: String,
        systemImage: String,
        badge: Int = 0
    ) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            selectedTab = tab
        } label: {
            VStack(spacing: isCompact ? 0 : 2) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: systemImage)
                        .font(.system(size: isCompact ? 18 : 17, weight: .semibold))
                        .frame(width: 28, height: 22)
                    if badge > 0 {
                        Text(badge > 9 ? "9+" : "\(badge)")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(SekebunVisualLanguage.signal, in: Capsule())
                            .offset(x: 10, y: -7)
                            .accessibilityHidden(true)
                    }
                }
                if !isCompact {
                    Text(title)
                        .font(SekebunTypography.chip)
                        .lineLimit(1)
                }
            }
            .foregroundStyle(isSelected ? SekebunVisualLanguage.accent : Color.secondary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: SekebunVisualLanguage.minimumTapTarget - (isCompact ? 12 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel(title: title, badge: badge, selected: isSelected))
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
        .accessibilityIdentifier("shell-tab-\(tab.accessibilityID)")
    }

    private func accessibilityLabel(title: String, badge: Int, selected: Bool) -> String {
        var label = title
        if selected { label += ", selected" }
        if badge > 0 { label += ", \(badge) waiting" }
        return label
    }

    /// Detached on purpose: a toolbar + reads as "add a screen", this reads as Record.
    private var recordButton: some View {
        Menu {
            Button("Log harvest", systemImage: "basket") {
                onRecordHarvest()
            }
            .accessibilityIdentifier("record-log-harvest")
            Button("Log expense", systemImage: "cart") {
                onRecordExpense()
            }
            .accessibilityIdentifier("record-log-expense")
            Button("Photo", systemImage: "camera") {
                onRecordPhoto()
            }
            .accessibilityIdentifier("record-photo")
        } label: {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                SekebunVisualLanguage.signal,
                                SekebunVisualLanguage.outflow
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "plus")
                    .font(.system(size: isCompact ? 18 : 20, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(
                width: isCompact ? ShellChromeMetrics.compactRecordSize : ShellChromeMetrics.recordSize,
                height: isCompact ? ShellChromeMetrics.compactRecordSize : ShellChromeMetrics.recordSize
            )
            .sekebunGlass(
                in: Circle(),
                tint: SekebunVisualLanguage.recordGlow,
                interactive: true
            )
            .contentShape(Circle())
        }
        .accessibilityLabel("Record")
        .accessibilityHint("Log harvest, log expense, or add a photo")
        .accessibilityIdentifier("global-capture-button")
    }
}

extension AppTab {
    var accessibilityID: String {
        switch self {
        case .today: "today"
        case .kebun: "farm"
        case .inbox: "inbox"
        case .chat: "chat"
        }
    }
}
