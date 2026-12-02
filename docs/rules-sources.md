# Rules sources

Where the "Cómo se juega" tab of the in-app rules (`Porotos/Rules/RulesContent.swift`) comes from. "Cómo se anota" is not sourced here: it describes what the app does and follows [SPEC §4](SPEC.md#4-rules-per-game).

Consulted in December 2026. Only pages that were actually read are listed. Pages are summarized by a fetch tool, not read verbatim, and several are secondary sources (see "Caveats").

## Truco

Sources read:

1. Wikipedia (es), "Truco argentino" — https://es.wikipedia.org/wiki/Truco_argentino
2. Pagat, "Argentinean Truco" — https://pagat.com/put/truco_ar.html
3. Provincia de Buenos Aires, Juegos Bonaerenses, truco regulation for older adults (PDF, text read locally) — https://juegos.gba.gob.ar/wp-content/uploads/2026/reglamentos/especificos/deportes_adultos_mayores/truco.pdf
4. La Capital, "Cómo jugar al truco: las reglas del juego de cartas más popular de la Argentina" — https://www.lacapital.com.ar/informacion-general/como-jugar-al-truco-las-reglas-del-juego-cartas-mas-popular-la-argentina-n2626548.html/amp

Reference chosen: the Buenos Aires province regulation (3) for the numbers, cross-checked with Wikipedia (1) and Pagat (2). It is an official regulation and its envido table is complete; the other three agree on every value used in the app text.

Agreed by all: 40-card Spanish deck; truco 2, retruco 3, vale cuatro 4; not wanted gives the previous call (1, 2, 3); envido 2, real envido 3; not wanted envido gives 1; envido tanto = two cards of one suit + 20, figures 0, otherwise the highest card, maximum 33; envido ties go to the mano; flor = 3 points and cancels the envido; card order (bravas, then 3, 2, false aces, figures, false sevens, 6, 5, 4).

Disagreements and how they were resolved:

- **Target.** Pagat says 30 only; La Capital and Wikipedia say 15 or 30 by agreement; the Buenos Aires regulation plays one chico of 40 (20 malas, 20 buenas). Text says 15 or 30, as the app does. The 40-point chico is not mentioned.
- **Flor.** Optional and agreed beforehand (Wikipedia, La Capital); mandatory when held (Pagat, Buenos Aires regulation says "se jugará con flor"). Text: "solo si la mesa lo acuerda". Contraflor is 6 in all; the "con flor me achico" payout differs (Pagat 1 per announcement, Buenos Aires regulation 4), so it is left out.
- **Falta envido.** Wikipedia and La Capital: the points the leader needs, or the whole match when both are in malas; the regulation: whatever completes the chico if in malas, what the rival lacks if in buenas. Owner decision (2026-12-02): both teams in malas, it is worth the whole match; once either team is in buenas, it is worth what the leader lacks to finish. The text says so.
- **Not-wanted combined envidos.** Tables differ slightly (for example envido+envido not wanted is 2 in Wikipedia and in the regulation, 3 in the La Capital summary of its own table). Text only states the single-call value (1) and "o lo que ya estaba cantado".
- **Tied tricks.** Pagat and the regulation: if all three tie, the mano wins; if the first ties, the second decides. Text follows that.

Variant gaps with the app: Porotos has no flor option and no 40-point chico; the text mentions flor neutrally ("solo si la mesa lo acuerda").

## Generala

Sources read:

1. Wikipedia (es), "Generala" — https://es.wikipedia.org/wiki/Generala
2. Wikipedia (en), "Generala" — https://en.wikipedia.org/wiki/Generala
3. Cartas.gg, "Reglas de la generala" — https://cartas.gg/reglas/generala
4. Revista Mecha, "Generala: Tutorial Sencillo" — https://revistamecha.com.ar/generala-tutorial-sencillo/
5. Focus (focusgn), "Reglas de póker generala" — https://focusgn.com/latinoamerica/reglas-de-poker-generala
6. GoldCup, "Reglas de la generala" — https://www.goldcup.games/es/generala/

Reference chosen: Cartas.gg (3) plus Revista Mecha (4). Both are Argentine-oriented, give the full 11-box sheet with armada/servida values and the doble generala at 100, and match Wikipedia (es) and Focus on the shared numbers. These are the values already in the app.

Agreed: up to 3 rolls, 5 dice; 1 to 6 sum only that face; escalera 20/25, full 30/35, póker 40/45, generala 50; generala doble 100 and only after a generala; tachar scores 0; highest total wins.

Disagreements and how they were resolved:

- **Servida generala.** Wikipedia (es), Cartas.gg, Revista Mecha, Focus, GoldCup, Wikipedia (en): wins the game at once. Cartas.gg lists as a table variant "worth only 50 and play continues". No source gives the app's 55 for the option off (SPEC §4.2). Owner decision (2026-12-02): keep 55, consistent with every other served play being worth 5 more than armada. The text presents it as the variant where the served Generala does not end the Match.
- **Generala crossed out.** Wikipedia (en), Focus and GoldCup: a servida generala does not win if the generala box was already crossed out. Not in the text, and Porotos does not check it.
- **Generala value.** 60 (and doble 120) in some versions (Wikipedia en and es, GoldCup, Cartas.gg variant list). Text uses 50/100.
- **Escalera 3-4-5-6-1.** Accepted by many tables, not all. Text says "en muchas mesas".
- **Servida on 1 to 6.** Not applicable (Cartas.gg). Matches the app.
- **Doble generala.** Optional box (Wikipedia es says tables may drop it, leaving 10 categories); a servida doble does not win (Wikipedia en). The app always has 11 categories.
- **Ties.** One more round (Focus, GoldCup) vs. not specified. The app declares shared winners; text does not describe tiebreakers.

## Burako

Sources read:

1. Provincia de Buenos Aires, Juegos Bonaerenses, burako regulation for older adults, two players (PDF, text read locally) — https://juegos.gba.gob.ar/wp-content/uploads/2026/reglamentos/especificos/deportes_adultos_mayores/burako.pdf
2. Pagat, "Burako" — https://pagat.com/rummy/burako.html
3. Wikipedia (es), "Buraco" — https://es.wikipedia.org/wiki/Buraco
4. Gambiter, "Burako" — https://gambiter.com/cards/rummy/burako.html (follows the Pagat text; counted as a mirror, not an independent source)
5. Focus (focusgn), "Reglas del Burako" — https://focusgn.com/latinoamerica/burako-reglas (overview only: no values)

Not read: the Ruibal (maker of the Argentine box) rulebook PDFs. Their URLs, as listed in search results, returned 404, so the Ruibal claims below come only from a search-result excerpt and are unverified. Owner: please check the box rules directly. For now (2026-12-02) the owner accepts the excerpt as valid.

Reference chosen: Pagat (2) for the full rules, with the Buenos Aires regulation (1) as the Argentine confirmation of every value. They agree exactly on tile values, canastas of 7+, pura 200, impura 100, cierre 100, 100 against for not taking the muerto, and the requirement to close (a canasta plus the muerto taken). They are the ones the app already uses.

Disagreements and how they were resolved:

- **Canasta values.** Wikipedia (es): 300 clean, 100 dirty, plus bonuses for 2s and aces canastas. Pagat mentions 500/300 as a variation. Text uses 200/100.
- **Muerto.** Pagat and the regulation: −100 for not taking it; no bonus for taking it. A search-result excerpt of Ruibal's rulebook says +100 for taking it (optional). The app offers three muerto options (SPEC §4.3). Text says "restás 100" and "según cómo se arregle la mesa, levantarlo puede sumar 100".
- **Closing requirement.** Wikipedia (es): at least two clean canastas and one dirty one, plus asking the partner. Pagat and the regulation: one canasta of any kind and the muerto taken. Text follows Pagat and the regulation. The app does not validate closing.
- **Target.** 3000 (Pagat, Wikipedia es); 1500 in the two-player regulation. Text: "casi siempre 3000".
- **Wildcards.** Regulation: jokers and 2s, up to two wildcards in a game when tiles are in 2:1 ratio. Pagat: one wildcard per meld, with one exception for a 2 in its natural place. Owner decision (2026-12-02): up to two wildcards per meld. The text says so.
- **Players and deal.** Pagat: four players in pairs, 11 tiles each, two muertos of 11. The regulation: two players, 12 tiles each. Text says "de a cuatro en dos parejas, aunque también se juega de a dos" and only gives 11 tiles for the standard deal.

## Caveats

- Several pages (Cartas.gg, Revista Mecha, Focus, GoldCup, La Capital, Wikipedia es) are web articles and not official rulebooks. No official Truco or Generala federation rulebook was found; the closest are the Buenos Aires province regulations.
- Wikipedia (es) "Truco argentino" carries a cleanup banner about inconsistent rules.
- The fetch tool summarized pages; it may have mistranscribed details. Numbers above that matter were cross-checked across at least two sources.

## Owner decisions (2026-12-02)

- Generala: a served Generala with "Generala servida gana" off is worth 55.
- Burako: Pagat's values and closing rule (pure 200, dirty 100, close with one canasta plus the muerto taken); up to two wildcards per meld.
- Truco: flor only if the table agrees; falta envido depends on malas/buenas as above.
- Not mentioned in the text: the 1500 two-player Burako target and the 40-point Truco chico.
