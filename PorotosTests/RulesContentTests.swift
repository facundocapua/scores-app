import Testing
@testable import Porotos

struct RulesContentTests {
    @Test func everyGameHasContentInBothTabs() {
        for kind in GameKind.allCases {
            for tab in RulesContent.Tab.allCases {
                let sections = RulesContent.sections(for: kind, tab: tab)
                #expect(!sections.isEmpty, "\(kind) \(tab)")
                for section in sections {
                    #expect(!section.heading.isEmpty)
                    #expect(!section.paragraphs.isEmpty || !section.bullets.isEmpty || section.table != nil)
                }
            }
        }
    }

    @Test func tablesAreRectangular() {
        for kind in GameKind.allCases {
            for tab in RulesContent.Tab.allCases {
                for table in RulesContent.sections(for: kind, tab: tab).compactMap(\.table) {
                    #expect(table.rows.allSatisfy { $0.count == table.headers.count })
                }
            }
        }
    }

    @Test func generalaTableHasArmadaAndServida() throws {
        let table = try #require(RulesContent.sections(for: .generala, tab: .howToPlay).compactMap(\.table).first)
        #expect(table.headers == ["Categoría", "Armada", "Servida"])
        #expect(table.rows.contains(["Escalera", "20", "25"]))
        #expect(table.rows.contains(["Generala doble", "100", "100"]))
    }

    @Test func variantNotes() {
        #expect(RulesContent.variantNote(.generala(.init(servedGeneralaWins: true))) == "En esta partida, la Generala servida gana.")
        #expect(RulesContent.variantNote(.generala(.init(servedGeneralaWins: false))).contains("55"))
        #expect(RulesContent.variantNote(.truco(.init(target: 30))).contains("a 30"))
        #expect(RulesContent.variantNote(.truco(.init(target: 15))).contains("a 15"))
        #expect(RulesContent.variantNote(.burako(.init(target: 3000, muerto: .addsAndSubtracts))) == "A 3000, el muerto suma y resta.")
        #expect(RulesContent.variantNote(.burako(.init(target: 2500, muerto: .subtractsOnly))) == "A 2500, el muerto solo resta.")
        #expect(RulesContent.variantNote(.burako(.init(target: 2000, muerto: .addsOnly))) == "A 2000, el muerto solo suma.")
    }
}
