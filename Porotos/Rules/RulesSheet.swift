import SwiftUI

/// The rules of a Game (SPEC §5.7): a native sheet with "Cómo se juega" and "Cómo se anota".
/// Opened from the Match "⋯" menu (with the Match's Variant highlighted) and from the New
/// Match screen (without it).
struct RulesSheet: View {
    var kind: GameKind
    var variant: RulesContent.VariantInfo?

    @Environment(\.dismiss) private var dismiss
    @State private var tab = RulesContent.Tab.howToPlay

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Picker("Reglas", selection: $tab) {
                        ForEach(RulesContent.Tab.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if let variant {
                        Label(RulesContent.variantNote(variant), systemImage: "checkmark.circle.fill")
                            .font(.headline)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.tint.opacity(0.15), in: .rect(cornerRadius: 12))
                            .accessibilityElement(children: .combine)
                    }

                    ForEach(RulesContent.sections(for: kind, tab: tab)) { section in
                        sectionView(section)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .navigationTitle("Reglas de \(kind.displayName)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
    }

    private func sectionView(_ section: RulesContent.Section) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(section.heading)
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            ForEach(section.paragraphs, id: \.self) { Text($0) }
            ForEach(section.bullets, id: \.self) { bullet in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("•").accessibilityHidden(true)
                    Text(bullet)
                }
            }
            if let table = section.table {
                tableView(table)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func tableView(_ table: RulesContent.Table) -> some View {
        VStack(spacing: 0) {
            row(table.headers, bold: true)
                .accessibilityHidden(true)
            ForEach(table.rows, id: \.self) { cells in
                Divider()
                row(cells, bold: false)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spokenRow(headers: table.headers, cells: cells))
            }
        }
        .padding(12)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
    }

    private func row(_ cells: [String], bold: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            ForEach(Array(cells.enumerated()), id: \.offset) { index, cell in
                Text(cell)
                    .font(bold ? .subheadline.bold() : .body)
                    .frame(maxWidth: .infinity, alignment: index == 0 ? .leading : .trailing)
                    .multilineTextAlignment(index == 0 ? .leading : .trailing)
            }
        }
        .padding(.vertical, 8)
    }

    /// "Escalera: Armada 20, Servida 25".
    private func spokenRow(headers: [String], cells: [String]) -> String {
        guard let first = cells.first else { return "" }
        let rest = zip(headers.dropFirst(), cells.dropFirst()).map { "\($0) \($1)" }
        return "\(first): \(rest.joined(separator: ", "))"
    }
}

#Preview {
    RulesSheet(kind: .generala, variant: .generala(.standard))
}
