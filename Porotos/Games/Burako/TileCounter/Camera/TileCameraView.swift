import SwiftUI

/// The live camera: preview with each tile marked, a running count, the torch and "Contar".
struct TileCameraView: View {
    var model: TileCounterModel
    var onClose: () -> Void

    @State private var camera = CameraController()
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ZStack {
                CameraPreview(session: camera.session)
                TileMarkers(tiles: camera.liveFrames.enumerated().map {
                    DetectedTile(id: $0.offset, frame: $0.element, state: .value(.joker))
                })
                if camera.failed {
                    Text("No se pudo abrir la cámara.")
                        .foregroundStyle(BurakoWorld.ink)
                        .padding()
                }
            }
            .aspectRatio(3.0 / 4.0, contentMode: .fit)
            .clipped()
            .accessibilityHidden(true)

            if camera.isLowLight {
                Label("Poca luz: probá con la linterna", systemImage: "flashlight.on.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BurakoWorld.ink)
                    .padding(.vertical, 8)
                    .accessibilityAddTraits(.updatesFrequently)
            }
            if let failureMessage {
                Text(failureMessage)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BurakoWorld.ink)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .accessibilityAddTraits(.updatesFrequently)
            }
            Spacer(minLength: 0)
            bottomBar
        }
        .background(BurakoWorld.background)
        .onAppear { camera.start() }
        .onDisappear { camera.stop() }
    }

    private var topBar: some View {
        HStack {
            Button("Cerrar", action: onClose)
                .frame(minWidth: 44, minHeight: 44)
            Spacer()
            Text(model.fieldTitle)
                .font(.headline)
                .lineLimit(1)
            Spacer()
            Button {
                camera.toggleTorch()
            } label: {
                Image(systemName: camera.torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                    .font(.title3)
                    .frame(width: 44, height: 44)
                    .background(camera.isLowLight ? BurakoWorld.action.opacity(0.35) : .clear, in: Circle())
            }
            .disabled(!camera.hasTorch)
            .accessibilityLabel("Linterna")
            .accessibilityValue(camera.torchOn ? "Encendida" : "Apagada")
        }
        .foregroundStyle(BurakoWorld.ink)
        .padding(.horizontal, 16)
    }

    private var bottomBar: some View {
        VStack(spacing: 10) {
            Text(camera.liveFrames.count == 1 ? "1 ficha a la vista" : "\(camera.liveFrames.count) fichas a la vista")
                .font(.subheadline)
                .foregroundStyle(BurakoWorld.dim)
                .accessibilityLabel(camera.liveFrames.count == 1 ? "1 ficha a la vista" : "\(camera.liveFrames.count) fichas a la vista")
            if model.isTestMode {
                Button(action: savePhotoOnly) {
                    Label(savedMessage ?? "Solo guardar foto", systemImage: "camera.badge.ellipsis")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .disabled(model.isAnalyzing || camera.failed || capturing)
                .accessibilityHint("Modo prueba: guarda la foto sin contar")
            }
            Button(action: count) {
                Group {
                    if model.isAnalyzing {
                        ProgressView().tint(BurakoWorld.ground2)
                    } else {
                        Text("Contar")
                            .font(DisplayFont.alfaSlabOne.scaled(20, relativeTo: .title3))
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    }
                }
                .foregroundStyle(BurakoWorld.ground2)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(BurakoWorld.action, in: RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            .disabled(model.isAnalyzing || camera.failed)
            .accessibilityLabel("Contar")
            .accessibilityHint("Congela la imagen y abre el repaso")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    @State private var capturing = false
    @State private var savedMessage: String?
    @State private var failureMessage: String?

    private func showFailure() {
        var text = "No se pudo tomar la foto. Probá de nuevo."
        if model.isTestMode, let reason = camera.lastFailure { text += " (\(reason))" }
        failureMessage = text
        Task {
            try? await Task.sleep(for: .seconds(4))
            failureMessage = nil
        }
    }

    private func savePhotoOnly() {
        guard !capturing else { return }
        capturing = true
        Task {
            defer { capturing = false }
            guard let frame = await camera.freeze() else { showFailure(); return }
            if let total = await model.savePhotoOnly(frame) {
                savedMessage = "Foto guardada · \(total) en total"
                try? await Task.sleep(for: .seconds(2))
                savedMessage = nil
            }
        }
    }

    private func count() {
        guard !capturing else { return }
        capturing = true
        Task {
            defer { capturing = false }
            guard let frame = await camera.freeze() else { showFailure(); return }
            await model.addShot(frame)
        }
    }
}
