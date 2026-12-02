import Foundation

/// The text of the rules sheet (SPEC §5.7), static per Game. "Cómo se juega" is the Argentine
/// rules at the table; "Cómo se anota" is what Porotos does and does not do (SPEC §4: a
/// scorekeeper, not a referee). The UI copy is Rioplatense Spanish.
enum RulesContent {
    enum Tab: String, CaseIterable, Identifiable {
        case howToPlay
        case howToScore

        var id: Self { self }

        var title: String {
            switch self {
            case .howToPlay: "Cómo se juega"
            case .howToScore: "Cómo se anota"
            }
        }
    }

    /// A table read row by row: VoiceOver says "first cell: header value, header value".
    struct Table: Equatable {
        var headers: [String]
        var rows: [[String]]
    }

    struct Section: Equatable, Identifiable {
        var heading: String
        var paragraphs: [String] = []
        var bullets: [String] = []
        var table: Table?

        var id: String { heading }
    }

    /// The Variant of a Match, to point out what applies in this Match.
    enum VariantInfo: Equatable {
        case truco(Truco.Variant)
        case generala(Generala.Variant)
        case burako(Burako.Variant)
    }

    static func sections(for kind: GameKind, tab: Tab) -> [Section] {
        switch (kind, tab) {
        case (.truco, .howToPlay): trucoHowToPlay
        case (.truco, .howToScore): trucoHowToScore
        case (.generala, .howToPlay): generalaHowToPlay
        case (.generala, .howToScore): generalaHowToScore
        case (.burako, .howToPlay): burakoHowToPlay
        case (.burako, .howToScore): burakoHowToScore
        }
    }

    /// The sentence that highlights the Match's Variant (for example, "En esta partida, la
    /// Generala servida gana.").
    static func variantNote(_ info: VariantInfo) -> String {
        switch info {
        case .truco(let variant):
            if variant.hasHalves {
                return "En esta partida se juega a 30: las malas llegan hasta 15 y las buenas hasta 30."
            }
            return "En esta partida se juega a 15, sin malas ni buenas."
        case .generala(let variant):
            if variant.servedGeneralaWins {
                return "En esta partida, la Generala servida gana."
            }
            return "En esta partida, la Generala servida vale 55 y no corta la partida."
        case .burako(let variant):
            let muerto = switch variant.muerto {
            case .addsAndSubtracts: "el muerto suma y resta"
            case .subtractsOnly: "el muerto solo resta"
            case .addsOnly: "el muerto solo suma"
            }
            return "A \(variant.target), \(muerto)."
        }
    }

    // MARK: - Truco

    private static let trucoHowToPlay = [
        Section(
            heading: "La idea",
            paragraphs: [
                "Se juega con la baraja española de 40 cartas (sin 8 ni 9), de a dos jugadores o de a dos parejas. En cada mano se reparten tres cartas a cada uno y se juega al mejor de tres bazas.",
                "Gana el primer equipo que llega a 15 o a 30 puntos, lo que se acuerde antes de empezar.",
            ]
        ),
        Section(
            heading: "Las cartas que matan",
            paragraphs: [
                "De mayor a menor: el 1 de espadas, el 1 de bastos, el 7 de espadas y el 7 de oros (las bravas); después los 3, los 2, los 1 de copas y de oros, los 12, 11 y 10, los 7 de copas y de bastos, y por último los 6, 5 y 4.",
                "Si se empata la primera baza, define la segunda; si se empatan las tres, gana el mano.",
            ]
        ),
        Section(
            heading: "Truco, retruco y vale cuatro",
            bullets: [
                "Sin cantos, la mano vale 1 punto.",
                "Truco: vale 2. Se puede subir con retruco (3) y vale cuatro (4).",
                "Si no se quiere, el que cantó se lleva el valor del canto anterior: 1 por el truco, 2 por el retruco, 3 por el vale cuatro.",
            ]
        ),
        Section(
            heading: "Envido",
            bullets: [
                "Se canta antes de tirar la primera carta. Envido vale 2 y real envido, 3. Se pueden juntar (envido y envido, envido y real envido…).",
                "Falta envido: depende de cómo va el partido. Si los dos equipos están en las malas, se juega el partido entero. Si alguno ya está en las buenas, vale lo que le falta al que va ganando para terminar.",
                "Si no se quiere, el que cantó se lleva 1 punto (o lo que ya estaba cantado).",
                "El tanto: con dos cartas del mismo palo, sumás sus valores más 20. Las figuras (10, 11 y 12) valen 0. Sin dos del mismo palo, vale la carta más alta. El máximo es 33. Si hay empate, gana el mano.",
            ]
        ),
        Section(
            heading: "Flor",
            paragraphs: [
                "Solo se juega si la mesa lo acuerda antes. Con tres cartas del mismo palo cantás flor y sumás 3 puntos. La flor anula el envido. Si los dos tienen flor, se puede subir con contraflor (6).",
            ]
        ),
        Section(
            heading: "Malas y buenas",
            paragraphs: [
                "En una partida a 30, los primeros 15 puntos son las malas y los otros 15, las buenas. A 15, no se divide.",
            ]
        ),
    ]

    private static let trucoHowToScore = [
        Section(
            heading: "Qué hace Porotos",
            bullets: [
                "Se juega a 15 o a 30 (por defecto, 30). No hay opciones de flor ni de formato.",
                "Tocá la columna del equipo, o su botón +1, para sumar un punto. El − queda al costado y no baja de 0.",
                "El número grande es el total corrido (por ejemplo, 18), no «3 buenas». Las malas y las buenas se ven en los fósforos y en la línea de puntos.",
                "Cuando un equipo llega al puntaje, gana y la partida termina sola. No se puede pasar.",
            ]
        ),
        Section(
            heading: "Qué no hace",
            bullets: [
                "El envido, la flor y los demás cantos se suman a mano: quien anota pone los puntos.",
                "No registra cada canto ni las manos.",
                "No hay empates, salvo en una partida terminada antes de tiempo.",
            ]
        ),
    ]

    // MARK: - Generala

    private static let generalaHowToPlay = [
        Section(
            heading: "La idea",
            paragraphs: [
                "Se juega con cinco dados y un cubilete. En tu turno tirás hasta tres veces: después de cada tiro apartás los dados que te sirven y volvés a tirar el resto. Al final anotás el resultado en una categoría de la planilla.",
                "Cada categoría se usa una sola vez. Si no te sirve ninguna, tachás una y anotás 0.",
            ]
        ),
        Section(
            heading: "Armada y servida",
            paragraphs: [
                "Una jugada es armada si la lograste en el segundo o tercer tiro, y servida si salió en el primero, con los cinco dados. La servida vale 5 puntos más.",
            ]
        ),
        Section(
            heading: "Los puntos",
            table: generalaTable
        ),
        Section(
            heading: "Las categorías",
            bullets: [
                "Del 1 al 6: sumás solo los dados de esa cara (tres 4 valen 12).",
                "Escalera: cinco dados seguidos, 1-2-3-4-5 o 2-3-4-5-6. En muchas mesas también vale 3-4-5-6-1.",
                "Full: tres dados iguales y dos iguales entre sí. Póker: cuatro iguales.",
                "Generala: cinco dados iguales.",
                "Generala doble: otra generala, solo si ya tenías la primera. No todas las planillas la traen.",
            ]
        ),
        Section(
            heading: "Generala servida",
            paragraphs: [
                "Si te sale generala en el primer tiro, en la mayoría de las mesas ganás la partida en el acto. En otras mesas no corta la partida: vale 55, como cualquier jugada servida que vale 5 más que armada.",
            ]
        ),
        Section(
            heading: "Al final",
            paragraphs: [
                "Cuando todos llenaron la planilla, se suma y gana el total más alto.",
            ]
        ),
    ]

    private static let generalaTable = Table(
        headers: ["Categoría", "Armada", "Servida"],
        rows: [
            ["Del 1 al 6", "Suma de esa cara", "No aplica"],
            ["Escalera", "20", "25"],
            ["Full", "30", "35"],
            ["Póker", "40", "45"],
            ["Generala", "50", "Gana la partida (o 55)"],
            ["Generala doble", "100", "100"],
        ]
    )

    private static let generalaHowToScore = [
        Section(
            heading: "Qué hace Porotos",
            bullets: [
                "De 2 a 6 jugadores, uno por columna, en el orden de los turnos. Cada uno tiene 11 categorías.",
                "Tocá una celda para anotar: se abre una hoja con los valores posibles, la opción servida (si corresponde) y «Tachar». Una celda ya anotada se puede cambiar, tachar o borrar.",
                "Con «Generala servida gana» activada, quien la saca servida gana en el acto. Si la desactivás, la servida vale 55.",
                "La partida termina cuando todos llenaron sus 11 categorías, con puntos o tachadas. Gana el total más alto; si hay empate arriba, ganan los dos, sin desempate.",
            ]
        ),
        Section(
            heading: "Qué no hace",
            bullets: [
                "El turno pasa solo al próximo jugador con categorías libres, pero es una guía, no una traba: podés anotar en la columna de cualquiera.",
                "No cuenta los tiros ni controla los dados. La única regla que exige es la de la generala doble: sin la generala con puntos, la doble solo se puede tachar. Al corregir, tampoco deja tachar ni borrar la generala si la doble tiene puntos.",
            ]
        ),
    ]

    // MARK: - Burako

    private static let burakoHowToPlay = [
        Section(
            heading: "La idea",
            paragraphs: [
                "Se juega con 106 fichas: dos de cada número del 1 al 13 en cuatro colores, y dos comodines. De a cuatro en dos parejas, aunque también se juega de a dos. Cada uno arranca con 11 fichas y arma juegos sobre la mesa: escaleras del mismo color (de tres o más) o piernas del mismo número en cualquier color (de tres o más).",
                "En tu turno robás del mazo o levantás el pozo, bajás lo que podés y dejás una ficha en el pozo.",
                "Gana quien primero llega a la meta, casi siempre 3000 puntos.",
            ]
        ),
        Section(
            heading: "Comodines",
            paragraphs: [
                "El comodín y el 2 reemplazan a cualquier ficha. Cada juego lleva hasta dos comodines. El 1 va al principio de la escalera o después del 13.",
            ]
        ),
        Section(
            heading: "Canastas",
            bullets: [
                "Una canasta es un juego de 7 fichas o más.",
                "Limpia (o pura): sin comodines. Suma 200.",
                "Sucia (o impura): con comodín. Suma 100.",
            ]
        ),
        Section(
            heading: "El muerto y cerrar",
            bullets: [
                "El muerto son 11 fichas aparte, una pila por pareja. Lo levantás cuando te quedás sin fichas, y seguís jugando con ellas.",
                "Si nunca levantaste el muerto, restás 100. Según cómo se arregle la mesa, levantarlo puede sumar 100.",
                "Cerrar es quedarte sin fichas. Hace falta haber levantado el muerto y tener al menos una canasta. Suma 100.",
            ]
        ),
        Section(
            heading: "Valores de las fichas",
            paragraphs: [
                "Las fichas que bajás suman y las que te quedan en la mano restan.",
            ],
            table: Table(
                headers: ["Ficha", "Puntos"],
                rows: [
                    ["Comodín", "50"],
                    ["2", "20"],
                    ["1", "15"],
                    ["Del 8 al 13", "10"],
                    ["Del 3 al 7", "5"],
                ]
            )
        ),
    ]

    private static let burakoHowToScore = [
        Section(
            heading: "Qué hace Porotos",
            bullets: [
                "Individual (2 a 4 jugadores) o 2 parejas. No se juega con 3 parejas.",
                "La meta es 3000 por defecto, o 2000, 2500 o la que quieras.",
                "Cada mano se anota con la calculadora: canastas limpias (× 200), sucias (× 100), fichas bajadas (suman), fichas en mano (restan), cerró (+100) y muerto.",
                "El muerto tiene tres opciones. Suma y resta: +100 si lo tomás, −100 si no. Solo resta: 0 y −100. Solo suma: +100 y 0.",
                "La partida termina en la mano en la que alguien llega a la meta o se pasa: gana el total más alto. Si hay empate arriba, se juega otra mano.",
            ]
        ),
        Section(
            heading: "Qué no hace",
            bullets: [
                "No cuenta las fichas una por una: sumás a mano las fichas bajadas y las que quedaron en la mano. En parejas, es un solo número por pareja.",
                "No valida que cerrar sea posible: te deja marcar «Cerró» sin canastas, y solo uno por mano. Los totales pueden dar negativo.",
            ]
        ),
    ]
}
