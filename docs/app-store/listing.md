# App Store listing (es-AR)

Paste-ready copy for App Store Connect. Store copy is in Spanish (Argentina); the notes are in English.
Character counts were measured with Python `len()` (Apple counts characters, not bytes).

## Name (max 30)

```
Porotos
```
7 characters.

## Subtitle (max 30)

```
Anotador de juegos de mesa
```
26 characters. Same as the brand commitment in `PRODUCT.md`.

## Promotional text (max 170)

```
Truco, Generala y Burako en un solo lugar. Gratis, sin anuncios y sin internet. Y para el Burako, contá los puntos de tus fichas con la cámara.
```
143 characters. Can be changed at any time without a new review.

## Keywords (max 100)

```
truco,generala,burako,puntos,marcador,planilla,tanteador,fichas,cartas,dados,canasta,rummy,contador
```
99 characters, comma-separated, no spaces. None of the words appear in the name or subtitle ("anotador", "juegos" and "mesa" are left out on purpose because the subtitle is already indexed). "rummy" and "canasta" help people who search for the family Burako belongs to.

## Description (max 4000)

1503 characters.

```
Dejá el papel y los porotos: Porotos te anota los puntos del Truco, la Generala y el Burako, con las reglas argentinas de siempre.

Abrís la app y ya estás anotando. Sin cuentas, sin registros y sin vueltas. Es gratis, no tiene anuncios ni compras dentro de la app, y funciona sin internet, así que anda igual en el quincho, en la casa de la abuela o donde sea que se arme la partida.

TRUCO
Dos equipos, malas y buenas, a 15 o a 30. Sumás o restás un punto con un toque, con los porotos dibujados como en la mesa. Si te equivocás, deshacés.

GENERALA
La planilla de toda la vida, con los jugadores en columnas. Anotás cada categoría, con servido y tachado, y la app suma por vos y te avisa de quién es el turno. Para 2 a 6 jugadores.

BURAKO
Una calculadora de mano para cada jugador o pareja: canastas limpias y sucias, fichas bajadas, fichas en mano, cierre y muerto. Y si no tenés ganas de sumar, apuntá la cámara a tus fichas y Porotos cuenta los puntos por vos. Todo se hace en tu teléfono: la imagen no se guarda ni sale de ahí.

PARA LA MESA
- Guardá a tu barra: armá tu lista de jugadores y elegilos en dos toques.
- Historial de partidas con la gente de siempre.
- Retomá una partida cuando quieras: se guarda sola, aunque cierres la app.
- Pensada para leer de lejos, de noche y con una sola mano, con letra grande y VoiceOver.
- Jugá de nuevo con los mismos jugadores en un toque.

Tus datos quedan en tu teléfono. Porotos no recopila nada.

¿Dudas o ideas? Escribinos a me@facundocapua.dev.
```

Claims checked against the app: free, no ads, offline, 2-6 Generala players, Turn indicator, Rematch ("Revancha"), draft restore, Undo, camera counting for Burako (image analyzed on device, not saved). "En dos toques" for the roster is loose copy; reword if the picker takes more taps. The count above is for the description as pasted (recount if you edit).

## Other fields

- Support URL: https://facundocapua.github.io/scores-app/soporte/
- Privacy policy URL: https://facundocapua.github.io/scores-app/privacidad/
- Marketing URL (optional): https://facundocapua.github.io/scores-app/
- The pages live in `site/` and are deployed by `.github/workflows/pages.yml` on push to main (the URLs are also in `project.yml`). Check that they load before submitting.
- Copyright: `2026 Facundo Capua`
- Price: Free. In-app purchases: none.

## Category

- Primary: Utilities. It is a scorekeeper, not a game, so Games could invite a mismatch in review.
- Secondary: Games > Board (helps people looking for board and card games). Owner decision: swap them if you prefer discoverability in Games.

## Age rating (questionnaire answers)

All "None" / "No":

- Cartoon or fantasy violence, realistic violence, sexual content or nudity, profanity or crude humor, horror or fear themes, mature or suggestive themes, alcohol/tobacco/drugs references, medical or treatment information: None.
- Simulated gambling: None. Truco, Generala and Burako are only scored; there are no bets, no stakes and no dice are simulated.
- Contests: None. Gambling (real money): No. Unrestricted web access: No. User-generated content / chat: No. Loot boxes: No.
- Health or wellness topics, parental controls, age assurance: No.

Expected result: 4+. Apple's newer questionnaire may add questions; keep answering "None".
