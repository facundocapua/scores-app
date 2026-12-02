import SwiftUI
import UIKit

/// The "Modo prueba del contador" block of "Acerca de Porotos". To be removed after measuring
/// (together with this folder and the one line that places it in `AboutView`).
struct CounterTestModeSection: View {
    @AppStorage(CounterTestMode.defaultsKey) private var isOn = false
    @State private var files: [URL] = []
    @State private var copied = false
    @State private var confirmClear = false

    var body: some View {
        Section {
            Toggle("Modo prueba del contador", isOn: $isOn)
                .frame(minHeight: 44)
            if isOn {
                Button(copied ? "Copiado" : "Copiar resultados") {
                    UIPasteboard.general.string = CounterLog.render(TestModeStore.loadLog())
                    copied = true
                }
                .frame(minHeight: 44)
                if files.isEmpty {
                    Text("Todavía no hay tomas guardadas.")
                        .foregroundStyle(.secondary)
                } else {
                    ShareLink(items: files) {
                        Label("Compartir tomas guardadas (\(files.count / 2))", systemImage: "square.and.arrow.up")
                    }
                    .frame(minHeight: 44)
                    Button("Borrar tomas guardadas", role: .destructive) { confirmClear = true }
                        .frame(minHeight: 44)
                }
            }
        } footer: {
            Text(isOn
                 ? "Las tomas se guardan solo en la carpeta de Porotos, no en Fotos. Se pueden compartir desde acá."
                 : "Apagado: no se guarda nada. Sirve para medir el contador de fichas con la cámara.")
        }
        .onAppear { files = TestModeStore.exportURLs() }
        .onChange(of: isOn) { _, _ in files = TestModeStore.exportURLs(); copied = false }
        .confirmationDialog("¿Borrar las tomas guardadas?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Borrar", role: .destructive) { TestModeStore.clear(); files = [] }
            Button("Cancelar", role: .cancel) {}
        }
    }
}
