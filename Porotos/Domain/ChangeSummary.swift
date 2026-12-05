import Foundation

/// Short Spanish descriptions of a change, for the Undo toast and the Undo button's
/// accessibility label (SPEC §3.4). Pure, so they can be tested without a screen.
enum ChangeSummary {
    static let reorder = "Cambio de orden"
    static let endedEarly = "Fin de la partida"

    /// "+1 Ellos", "−1 Nosotros".
    static func truco(_ change: EntryLog<Truco.Entry>.LastChange?, names: [String]) -> String? {
        switch change {
        case let .added(entry, _):
            return "\(entry.points > 0 ? "+" : "−")\(abs(entry.points)) \(name(entry.team, names))"
        case .reordered:
            return reorder
        default:
            return nil
        }
    }

    /// "Full de Ana", "Full de Ana tachado", "Full de Ana corregido", "Full de Ana borrado".
    static func generala(_ change: EntryLog<Generala.Entry>.LastChange?, names: [String]) -> String? {
        func cell(_ entry: Generala.Entry) -> String {
            "\(entry.category.title) de \(name(entry.participant, names))"
        }
        switch change {
        case let .added(entry, _):
            return entry.mark.isScratched ? "\(cell(entry)) tachado" : cell(entry)
        case let .edited(_, entry, _):
            return entry.mark.isScratched ? "\(cell(entry)) tachado" : "\(cell(entry)) corregido"
        case let .removed(entry, _):
            return "\(cell(entry)) borrado"
        case .reordered:
            return reorder
        case nil:
            return nil
        }
    }

    /// "Mano 3", "Mano 2 corregida".
    static func burako(_ change: EntryLog<Burako.Hand>.LastChange?) -> String? {
        switch change {
        case let .added(_, index):
            return "Mano \(index + 1)"
        case let .edited(_, _, index):
            return "Mano \(index + 1) corregida"
        case let .removed(_, index):
            return "Mano \(index + 1) borrada"
        case .reordered:
            return reorder
        case nil:
            return nil
        }
    }

    private static func name(_ index: Int, _ names: [String]) -> String {
        names.indices.contains(index) ? names[index] : ""
    }
}
