import SwiftUI

/// The look of the Undo toast in a Game's world (`DESIGN.md`).
struct UndoToastStyle {
    var background: Color
    var ink: Color
    var accent: Color
    /// Lifts the toast above whatever the Game keeps at the bottom of its screen.
    var bottomInset: CGFloat
}

extension Match {
    /// The Undo button's accessibility label: "Deshacer +1 Ellos". On the end screen of a Match
    /// that Ended early, Undo only reverts the ending.
    func undoLabel<R: GameRules>(
        _ rules: R.Type,
        describe: (EntryLog<R.Entry>.LastChange?) -> String?
    ) -> String {
        if endedEarly { return "Deshacer: \(ChangeSummary.endedEarly)" }
        guard let log = try? log(rules), let text = describe(log.lastChange) else { return "Deshacer" }
        return "Deshacer \(text)"
    }
}

extension View {
    /// After every change to the Match's Entries (from any screen or sheet), a toast near the
    /// bottom names it with a "Deshacer" button, so a wrong tap is noticed and reverted with
    /// one thumb. After an Undo it confirms what was reverted. It hides itself after a few
    /// seconds and is announced to VoiceOver.
    func undoToast<R: GameRules>(
        match: Match,
        rules: R.Type,
        style: UndoToastStyle,
        describe: @escaping (EntryLog<R.Entry>.LastChange?) -> String?,
        onUndo: @escaping () -> Void
    ) -> some View {
        modifier(UndoToastModifier(match: match, rules: rules, style: style, describe: describe, onUndo: onUndo))
    }
}

/// What the toast says and whether it offers "Deshacer".
struct UndoToastContent: Equatable {
    var id = UUID()
    var text: String
    var offersUndo: Bool

    /// What VoiceOver reads when it appears.
    var announcement: String { offersUndo ? "\(text). Podés deshacer." : text }
}

private struct UndoToastModifier<R: GameRules>: ViewModifier {
    let match: Match
    let rules: R.Type
    let style: UndoToastStyle
    let describe: (EntryLog<R.Entry>.LastChange?) -> String?
    let onUndo: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var toast: UndoToastContent?
    @State private var seen: (count: Int, text: String?)?

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let toast {
                    toastView(toast)
                        .padding(.horizontal, 16)
                        .padding(.bottom, style.bottomInset)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(duration: 0.3), value: toast)
            .onAppear { seen = current() }
            .onChange(of: match.logData) { _, _ in changed() }
            .task(id: toast?.id) {
                guard toast != nil else { return }
                // VoiceOver users need longer to find the button.
                try? await Task.sleep(for: .seconds(voiceOver ? 8 : 4))
                if !Task.isCancelled { toast = nil }
            }
    }

    private func toastView(_ toast: UndoToastContent) -> some View {
        HStack(spacing: 12) {
            Text(toast.text)
                .font(.callout.weight(.semibold))
                .foregroundStyle(style.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            if toast.offersUndo {
                Button {
                    self.toast = nil
                    onUndo()
                } label: {
                    Text("Deshacer")
                        .font(.callout.weight(.bold))
                        .foregroundStyle(style.accent)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, toast.offersUndo ? 8 : 16)
        .padding(.vertical, 2)
        .frame(minHeight: 48)
        .background(style.background, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(style.ink.opacity(0.2), lineWidth: 1))
        .shadow(color: .black.opacity(0.3), radius: 8, y: 2)
        .accessibilityElement(children: .contain)
    }

    private func current() -> (count: Int, text: String?)? {
        guard let log = try? match.log(rules) else { return nil }
        return (log.changeCount, describe(log.lastChange))
    }

    private func changed() {
        guard let now = current() else { return }
        defer { seen = now }
        guard let before = seen else { return }
        let content: UndoToastContent
        if now.count > before.count, let text = now.text {
            content = UndoToastContent(text: text, offersUndo: true)
        } else if now.count < before.count, let text = before.text {
            content = UndoToastContent(text: "Deshecho: \(text)", offersUndo: false)
        } else {
            return
        }
        toast = content
        AccessibilityNotification.Announcement(content.announcement).post()
    }
}
