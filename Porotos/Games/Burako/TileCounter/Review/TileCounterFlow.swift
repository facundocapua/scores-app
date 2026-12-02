import AVFoundation
import SwiftUI

/// Camera and review for one field, as a full-screen cover. Confirming hands the total to the
/// caller, which replaces the field's value; closing changes nothing.
struct TileCounterFlow: View {
    var fieldTitle: String
    var onConfirm: (Int) -> Void
    var onClose: () -> Void

    @State private var model: TileCounterModel

    init(fieldTitle: String, onConfirm: @escaping (Int) -> Void, onClose: @escaping () -> Void) {
        self.fieldTitle = fieldTitle
        self.onConfirm = onConfirm
        self.onClose = onClose
        _model = State(initialValue: TileCounterModel(fieldTitle: fieldTitle))
    }

    var body: some View {
        Group {
            switch model.phase {
            case .camera:
                TileCameraView(model: model, onClose: onClose)
            case .review:
                TileReviewView(
                    model: model,
                    onAddShot: { model.phase = .camera },
                    onConfirm: onConfirm,
                    onCancel: onClose
                )
            }
        }
        .environment(\.colorScheme, .dark)
        .tint(BurakoWorld.action)
    }
}

/// What tapping the camera button does, given the permission.
enum TileCameraAccess {
    case ready
    case needsPermission
    case denied
    case noCamera

    static var current: TileCameraAccess {
        guard TileCameraAvailability.hasCamera else { return .noCamera }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return .ready
        case .notDetermined: return .needsPermission
        default: return .denied
        }
    }
}
