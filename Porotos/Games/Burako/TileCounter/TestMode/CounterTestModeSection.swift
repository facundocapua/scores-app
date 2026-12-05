import SwiftUI
import UIKit

/// The "Modo prueba del contador" block of "Acerca de Porotos". To be removed after measuring
/// (together with this folder and the one line that places it in `AboutView`).
struct CounterTestModeSection: View {
    @AppStorage(CounterTestMode.defaultsKey) private var isOn = false
    @State private var photos = 0
    @State private var copied = false
    @State private var confirmClear = false

    var body: some View {
        Section {
            Toggle("Modo prueba del contador", isOn: $isOn)
                .frame(minHeight: 44)
            if isOn {
                Button(copied ? "Copiado" : "Copiar resultados") {
                    UIPasteboard.general.string = CounterLog.render(TestModeStore.shared.loadLog())
                    copied = true
                }
                .frame(minHeight: 44)
                if photos == 0 {
                    Text("Todavía no hay fotos guardadas.")
                        .foregroundStyle(.secondary)
                } else {
                    Text(photos == 1 ? "1 foto guardada" : "\(photos) fotos guardadas")
                        .foregroundStyle(.secondary)
                    ShareLink(
                        item: TestModeArchive(folder: TestModeStore.shared.folder),
                        preview: SharePreview("Fotos de prueba de Porotos")
                    ) {
                        Label("Compartir fotos (.zip)", systemImage: "square.and.arrow.up")
                    }
                    .frame(minHeight: 44)
                    Button("Borrar fotos guardadas", role: .destructive) { confirmClear = true }
                        .frame(minHeight: 44)
                }
            }
        } footer: {
            Text(isOn
                 ? "Cada vez que contás se guarda la foto en tamaño completo, solo en la carpeta de Porotos (no en Fotos). Se comparten desde acá."
                 : "Apagado: no se guarda nada. Sirve para medir el contador de fichas con la cámara.")
        }
        .onAppear { photos = TestModeStore.shared.photoCount() }
        .onChange(of: isOn) { _, _ in photos = TestModeStore.shared.photoCount(); copied = false }
        .confirmationDialog("¿Borrar las fotos guardadas?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Borrar", role: .destructive) { TestModeStore.shared.clear(); photos = 0 }
            Button("Cancelar", role: .cancel) {}
        }
    }
}
