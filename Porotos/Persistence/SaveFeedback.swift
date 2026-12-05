import SwiftData
import SwiftUI

/// A short, non-blocking message for the screens: a failed save, or a store that was set aside.
@MainActor
@Observable
final class Feedback {
    static let shared = Feedback()

    static let saveFailed = "No se pudo guardar. Probá de nuevo."

    private(set) var message: String?
    private var dismissal: Task<Void, Never>?

    func show(_ text: String, for seconds: Double = 3) {
        message = text
        dismissal?.cancel()
        dismissal = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { self?.message = nil }
        }
    }
}

extension ModelContext {
    /// Runs a write. If it throws, everything it changed is rolled back (so the screen and the
    /// store agree, and nothing half-written is saved later) and the user gets a short message.
    /// Returns whether it worked.
    @MainActor
    @discardableResult
    func attempt(_ write: () throws -> Void) -> Bool {
        do {
            try write()
            return true
        } catch {
            rollback()
            Feedback.shared.show(Feedback.saveFailed)
            return false
        }
    }
}

extension Match {
    /// `match.attempt { try match.undo(Truco.self) }`: a failed write is rolled back and shown.
    @MainActor
    @discardableResult
    func attempt(_ write: () throws -> Void) -> Bool {
        guard let modelContext else {
            Feedback.shared.show(Feedback.saveFailed)
            return false
        }
        return modelContext.attempt(write)
    }
}

private struct FeedbackBanner: ViewModifier {
    var feedback = Feedback.shared

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let message = feedback.message {
                Text(message)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.bottom, 72)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .accessibilityAddTraits(.updatesFrequently)
                    .allowsHitTesting(false)
            }
        }
        .animation(.default, value: feedback.message)
        .onChange(of: feedback.message) { _, message in
            if let message { AccessibilityNotification.Announcement(message).post() }
        }
    }
}

extension View {
    /// Shows `Feedback` messages at the bottom. Put it on the root and on each full-screen cover.
    func feedbackBanner() -> some View { modifier(FeedbackBanner()) }
}
