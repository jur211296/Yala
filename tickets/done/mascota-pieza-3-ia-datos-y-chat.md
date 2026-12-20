---
id: mascota-pieza-3-ia-datos-y-chat
status: done
priority: medium
area: "mascota-yala-ia"
created: 2026-12-19
updated: 2026-12-19
source: "encargo 2026-12-19 · Mascota 3/4 (card YAL-622, opciones 4A y 5C)"
---

# Mascota 3/4: las salidas de IA las dice la Gota y el chat se presenta y firma

Opciones 4A y 5C de la revisión profunda de la mascota (card YAL-618, aprobada por Jürgen).

## Qué cambia para quien usa Yala

- **Estadísticas:** el resumen de IA, las observaciones de IA, lo que la IA juntó en los gastos hormiga y su consejo
  salen del globo de la Gota de 56 pt. Dos observaciones seguidas son dos globos de la misma Gota. Mientras la IA
  piensa, la Gota pone cara de pensar; si falla, cara de «Uy» con «Reintentar» cuando sirve.
- **Gastos hormiga sin permiso de IA:** la Gota ofrece juntar los nombres parecidos con el botón «Juntarlas».
- **Sugerencia de presupuesto:** la dice la Gota, con «Usar …» y «Ahora no» dentro del globo.
- **Aviso de IA de la Bandeja:** lo dice la Gota, con «Activar la IA» y «Ahora no» (antes, una X).
- **Chat de Yala IA:** vacío, la Gota grande (96 pt) se presenta: «Hola, soy Yala IA. Puedo ayudarte con esto:» encima de
  las opciones. Cada respuesta lleva la cara de 40 pt a la izquierda y «Yala IA» encima. El «?» del chat sigue.
- Con la mascota apagada, todo queda como antes. Con texto de accesibilidad, la Gota se esconde y el texto se queda.
  VoiceOver lee «Yala IA: …» y la Gota es decoración.
- Textos nuevos en `MascotaChat.strings` de los 16 idiomas.

## Decidido sin consultar

- Estadísticas y la sugerencia de presupuesto preguntan al interruptor de presupuestos e hitos; la Bandeja y el chat, al
  de Yala IA.
- En gastos hormiga, las filas de cada tienda siguen siendo filas debajo de los globos: abren los registros.
- El titular de lo que juntó la IA pasa a la voz de la Gota («Junté los nombres de una misma tienda.»): «Yala IA juntó…»
  bajo el nombre «Yala IA» se repetía. En polaco va impersonal para no fijarle género a la Gota.
- La X del aviso de la Bandeja pasa a «Ahora no», con el mismo efecto (no vuelve en 30 días).
- La cara del saludo del chat se queda chica (28) como en la maqueta; las respuestas, 40 con el nombre. «Pensando…»
  hereda los 40 sin tocar su fichero.
- La Gota grande del chat no sale con texto de accesibilidad.
- «Ocultar montos» sigue rigiendo solo en el Panel: las salidas de IA de Estadísticas no enmascaraban cifras y siguen así.

## Saltado o asumido sin preguntar

- Mobbin: no hay conector de Mobbin en la sesión; se validó contra las referencias de Mobbin que ya trae la revisión
  aprobada (Duolingo con Duo a la izquierda y Fable presentándose grande).
- Capturas «antes»: las reales del 18-dic de la propuesta aprobada (`docs/propuestas/2026-12-18-…/img/` 09, 10, 12, 16
  y 17), que muestran estas pantallas sin la Gota.
- Fuera del `toca:`, dos pruebas:
  - `YalaTests/ContentTransitionsWiringTests.swift`, una línea: cuenta los «Analizando…» de Estadísticas y ahora son 7
    (uno es la Gota pensando).
  - `YalaUITests/Flows/YalaAILoteDecidido07UITests.swift`: `test_personalization_proCanHideTheButton…` caía 3 de 3 y
    **también en la base** (`origin/2.4` a18e675f2, 2 de 2, medido compilándola aparte). Tras bajar hasta el interruptor
    de Yala IA, «Qué sale en el resumen» quedaba fuera de pantalla y la lista ya no la tenía cargada: la fila «Yala IA»
    de la mascota (14-dic) alargó Personalización. La prueba ahora sube hasta encontrarla; la clase entera, 12 de 12.
- Pruebas de interfaz: las 15 clases que elige el script del gate más cinco que tocan esto de lleno y quedaban fuera
  por el techo de 30 min (gastos hormiga con IA, el diseño del chat, la Bandeja con mascota, las tarjetas de IA de
  Tendencias y las filas de gastos hormiga).

## Pruebas

- `YalaTests/MascotaChat/MascotaPieza3Tests` (nueva, 11 casos) y `MascotaChatTests` actualizada (sangría de 40 pt).
- Unitarias del alcance: 19 suites, 193 casos.
- Interfaz: 20 clases (las 15 del script del gate y 5 añadidas a mano), 119 casos; un rojo que ya venía de la base,
  arreglado (arriba).
- Capturas después (Yala Dev, iPhone 17 Pro, claro y oscuro) en `capturas/despues-*`: Estadísticas, gastos hormiga,
  Observaciones, Bandeja, chat vacío y chat con respuesta.

## Para la pieza 4

- «Para decidir hoy» y la presencia por pestaña siguen sin la Gota (fuera de alcance por el encargo).
- «Tu mes en pocas palabras» de Tendencias (`TrendsTabView`, fuera del `toca:`) sigue como tarjeta con chispa, sin
  la Gota; solo su «Analizando…» y su error pasan por la Gota, porque vienen de `AIInsightCardComponents`.
- El botón «Generar con IA» de Tendencias para la cuenta gratis abre la oferta de Pro, no es una salida de IA: se dejó como estaba.

## Lección

- Una prueba de cableado que busca un literal (`muestraMascota(en: .presupuestosHitos)`) se rompe al cambiarlo por una
  constante con el mismo valor: antes de «limpiar» un literal, busca quién lo lee en `YalaTests/`.
