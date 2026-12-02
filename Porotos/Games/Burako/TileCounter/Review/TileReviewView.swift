import SwiftUI
import UIKit

/// The review (mandatory): the frozen frame with tappable markers, a row per group with a
/// stepper and the total, which stays blocked while a doubt is open.
struct TileReviewView: View {
    var model: TileCounterModel
    var onAddShot: () -> Void
    var onConfirm: (Int) -> Void
    var onCancel: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var selected: Selection?
    @State private var copied = false

    struct Selection: Identifiable {
        var shot: Int
        var tile: DetectedTile
        var id: String { "\(shot)-\(tile.id)" }
    }

    private var tally: TileTally { model.tally }
    private var shot: TileShot? { tally.shots.first { $0.id == model.selectedShot } ?? tally.shots.last }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if tally.shots.count > 1 { shotPicker }
                    if let shot { frame(shot) }
                    doubtsSection
                    groupsSection
                    totalSection
                    if model.isTestMode { testModeSection }
                    // At accessibility sizes the buttons scroll with the content, so they
                    // don't cover half the screen.
                    if dynamicTypeSize.isAccessibilitySize { actions }
                }
                .padding(16)
            }
            .background(BurakoWorld.background)
            .navigationTitle(model.fieldTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar", action: onCancel) }
            }
            .safeAreaInset(edge: .bottom) {
                if !dynamicTypeSize.isAccessibilitySize { actions.padding(.horizontal, 16).padding(.vertical, 8).background(.bar) }
            }
            .confirmationDialog(
                selected.map { dialogTitle($0.tile) } ?? "",
                isPresented: Binding(get: { selected != nil }, set: { if !$0 { selected = nil } }),
                titleVisibility: .visible,
                presenting: selected
            ) { selection in dialogButtons(selection) }
        }
        .environment(\.colorScheme, .dark)
        .tint(BurakoWorld.action)
        .foregroundStyle(BurakoWorld.ink)
    }

    // MARK: - Frame

    private var shotPicker: some View {
        Picker("Toma", selection: Binding(get: { shot?.id ?? 0 }, set: { model.selectedShot = $0 })) {
            ForEach(tally.shots) { Text("Toma \($0.id + 1)").tag($0.id) }
        }
        .pickerStyle(.segmented)
    }

    @ViewBuilder private func frame(_ shot: TileShot) -> some View {
        if let image = model.frames[shot.id] {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(image.size, contentMode: .fit)
                .overlay {
                    TileMarkers(
                        tiles: shot.tiles,
                        doubtIDs: Set(shot.doubts.map(\.id)),
                        showNotes: model.isTestMode,
                        onSelect: { selected = Selection(shot: shot.id, tile: $0) }
                    )
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .frame(maxHeight: dynamicTypeSize.isAccessibilitySize ? 220 : 300)
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Foto congelada con \(shot.tiles.count) fichas marcadas")
        }
    }

    // MARK: - Doubts

    @ViewBuilder private var doubtsSection: some View {
        let doubts = tally.openDoubts
        if doubts.isEmpty {
            Label("Sin dudas", systemImage: "checkmark.circle")
                .font(.subheadline)
                .foregroundStyle(BurakoWorld.dim)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text(doubts.count == 1 ? "Resolvé 1 duda para ver el total" : "Resolvé \(doubts.count) dudas para ver el total")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BurakoWorld.end)
                ForEach(Array(doubts.enumerated()), id: \.offset) { index, doubt in
                    Button { selected = Selection(shot: doubt.shot, tile: doubt.tile) } label: {
                        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                        layout {
                            Text("\(doubt.tile.noteForSpeech)")
                                .font(.body.weight(.semibold))
                            if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                            Text(tally.shots.count > 1 ? "Toma \(doubt.shot + 1)" : "Tocá para elegir")
                                .font(.footnote)
                                .foregroundStyle(BurakoWorld.dim)
                        }
                        .frame(minHeight: 44)
                        .padding(.horizontal, 12)
                        .background(BurakoWorld.surface, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(BurakoWorld.end, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Duda \(index + 1) de \(doubts.count): \(doubt.tile.noteForSpeech)")
                    .accessibilityHint("Elegí qué ficha es")
                }
            }
        }
    }

    // MARK: - Groups and total

    private var groupsSection: some View {
        VStack(spacing: 0) {
            ForEach(TileGroup.allCases, id: \.self) { group in
                groupRow(group)
                if group != TileGroup.allCases.last { Divider().overlay(BurakoWorld.ink.opacity(0.12)) }
            }
        }
        .padding(.horizontal, 12)
        .background(BurakoWorld.surface, in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder private func groupRow(_ group: TileGroup) -> some View {
        let count = tally.count(group)
        let label = VStack(alignment: .leading, spacing: 2) {
            Text(group.title)
            Text("\(group.points) puntos cada una · \(count * group.points)")
                .font(.footnote)
                .foregroundStyle(BurakoWorld.dim)
        }
        let number = Text("\(count)")
            .font(.title3.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(BurakoWorld.action)
        let stepper = Stepper("", onIncrement: { model.step(group, by: 1) }, onDecrement: { model.step(group, by: -1) })
            .labelsHidden()
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    label
                    HStack { number; Spacer(); stepper }
                }
            } else {
                HStack { label; Spacer(); number; stepper }
            }
        }
        .frame(minHeight: 44)
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(group.spoken(count: count))
        .accessibilityAdjustableAction { direction in
            model.step(group, by: direction == .increment ? 1 : -1)
        }
    }

    private var totalSection: some View {
        HStack {
            Text("Total")
            Spacer()
            if let total = tally.total {
                TileNumber(value: total, height: 30)
            } else {
                Text("Resolvé las dudas")
                    .font(.subheadline)
                    .foregroundStyle(BurakoWorld.dim)
            }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 12)
        .background(BurakoWorld.surface, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tally.total.map { "Total: \(Burako.grouped($0)) puntos" } ?? "Total bloqueado: quedan \(tally.openDoubts.count) dudas")
    }

    private var actions: some View {
        VStack(spacing: 8) {
            Button(action: onAddShot) {
                Text("Agregar otra toma")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(BurakoWorld.action, lineWidth: 1.5))
            }
            .buttonStyle(.plain)
            .foregroundStyle(BurakoWorld.action)
            Button {
                if let total = tally.total {
                    if model.isTestMode { model.recordLog() }
                    onConfirm(total)
                }
            } label: {
                Text("Usar este total")
                    .font(DisplayFont.alfaSlabOne.scaled(20, relativeTo: .title3))
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(BurakoWorld.ground2)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(BurakoWorld.action, in: RoundedRectangle(cornerRadius: 16))
                    .opacity(tally.total == nil ? 0.4 : 1)
            }
            .buttonStyle(.plain)
            .disabled(tally.total == nil)
            .accessibilityHint("Reemplaza el valor del campo")
        }
    }

    // MARK: - Decisions

    private func dialogTitle(_ tile: DetectedTile) -> String {
        if case .doubt(let doubt) = tile.state { return doubt.prompt }
        return "¿Qué ficha es?"
    }

    @ViewBuilder private func dialogButtons(_ selection: Selection) -> some View {
        let tile = selection.tile
        let resolve = { (resolution: TileResolution) in model.resolve(tile: tile.id, inShot: selection.shot, as: resolution) }
        if case .doubt(.sixOrNine) = tile.state {
            Button("Es un 6 (5 puntos)") { resolve(.group(.threeToSeven)) }
            Button("Es un 9 (10 puntos)") { resolve(.group(.eightToThirteen)) }
        } else {
            ForEach(TileGroup.allCases, id: \.self) { group in
                Button("\(group.title) (\(group.points) puntos)") { resolve(.group(group)) }
            }
        }
        Button("No es una ficha", role: .destructive) { resolve(.remove) }
        Button("Cancelar", role: .cancel) {}
    }

    // MARK: - Test mode

    private var testModeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Modo prueba")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(BurakoWorld.dim)
            Button(copied ? "Copiado" : "Copiar resultados") {
                UIPasteboard.general.string = CounterLog.render(model.logEntries)
                copied = true
            }
            .frame(minHeight: 44)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
