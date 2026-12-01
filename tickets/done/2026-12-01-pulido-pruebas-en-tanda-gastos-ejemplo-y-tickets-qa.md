---
id: 2026-12-01-pulido-pruebas-en-tanda-gastos-ejemplo-y-tickets-qa
status: done
priority: low
area: "l10n, qa"
created: 2026-12-01
updated: 2026-12-01
card: tablero-los-gastos-de-ejemplo-que-apunta-la-ia-s-asf8, tablero-pruebas-de-interfaz-que-fallan-en-tanda-hvp1, tablero-cerrar-los-20-tickets-de-la-carpeta-de-q-1mhf
source: "pedido de Jürgen del 1-dic-2026 06:08 (hallazgos de los cierres del 30-nov)"
---

# Gastos de ejemplo en el idioma de la app, pruebas en tanda y tickets de QA cerrados

## Gastos de ejemplo de la IA

Los dos borradores que la IA deja en la Bandeja de la semilla de prueba («Almuerzo equipo», «Taxi aeropuerto») salían en
español con la app en cualquier idioma: se vio al grabar el vídeo de vista previa 2.3 en inglés. Nacen en
`DevSeedDrafts.draftNoteA/B`, no en el chat.

- `DevSeedDrafts`: las dos líneas leen `L10n.SeedDrafts` (opción A de Jürgen, fuera del `toca:`).
- Claves `devseed.drafts.teamLunch` / `airportTaxi` en los 16 `Localizable.strings`. En los cuatro españoles el texto no
  cambia: las pruebas de interfaz corren fijas en español y buscan la fila por él.
- pt-PT lleva su texto («Almoço de equipa»): la paridad variante ⊇ padre lo exige, y Jürgen eligió añadir solo esas dos
  líneas aunque el encargo no tocaba pt-PT.
- Prueba: `YalaTests/GastosEjemploIAIdioma/GastosEjemploIAIdiomaTests` (16 idiomas, la semilla sigue el idioma, pt-PT).
- Evidencia: `~/Claude/entregas/2026-12-01-pulido-pruebas-en-tanda-gastos-ejemplo-y-tickets-qa/evidencia/antes.png` y
  `despues.png` (Bandeja con la app en inglés).

## Pruebas que fallaban en tanda

`CompartidoInvitarYEntradaUITests.test_anadirPersona…` y `CompartidoGratisSinProUITests.test_nuevoRegistro_botonCompartido…`
cayeron el 30-nov en el gate del PR de Dividir una boleta, en la espera de «pantalla quieta» tras escribir. Seis corridas
seguidas de las dos juntas, todas en verde: primeras en la tanda, detrás de `AsistenteGrupoUITests` (el orden real), con la
Mac a carga 66 y con el teclado del simulador en modo físico. En esa tanda eran las dos únicas que esperan «pantalla
quieta», así que la sospecha es el estado del simulador de esa sesión. No se tocaron las pruebas sin una causa medida.

## Tickets de `tickets/qa/`

Once pasan a `done` con su evidencia (QA guiado de la build 13 y barrido profundo del 1-dic, cada uno con su sección
«Cierre de QA»). Nueve siguen en QA con una línea «Falta: …» (visto bueno, decisión o despliegue de Dan).
