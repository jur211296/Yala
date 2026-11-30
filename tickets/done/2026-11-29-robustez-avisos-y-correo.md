---
id: 2026-11-29-robustez-avisos-y-correo
status: done
priority: high
area: "avisos, correo-banco, primeros-pasos, qa"
version: "2.3"
created: 2026-11-29
updated: 2026-11-29
source: "encargo «Robustez de avisos y correo» (lote aprobado por Jürgen el 29-nov-2026, 07:36 Lima)"
---

# Robustez de avisos y correo

Siete hallazgos de los cierres de la noche del 28 al 29 de noviembre. Seis se arreglan aquí; el primero va a su ticket.

## Qué cambia para la persona

1. **Dos ⌫ seguidos en el monto**: no se toca en este lote. Va a
   `tickets/backlog/2026-11-29-dos-borrados-rapidos-en-el-monto-dejan-uno-sin-efecto.md`, con el diagnóstico, la prueba
   que lo reproduce y la corrección propuesta. Motivo (decisión de Frank): la causa está en el reformateo del monto de
   `NewTransactionView.swift`, que el encargo prohibía tocar y que otra sesión de Yala cambiaba a la vez.
2. **El aviso con «Deshacer» ya no se lleva al aviso siguiente.** Tras «Apuntaste … · Deshacer», tocar «Deshacer» deja
   «Eliminaste … · Deshacer» en pantalla con su propio botón. Cada aviso tiene su turno y solo se cierra el suyo
   (`TurnoDelAviso`). El detalle de pagos ya no necesita pedir el aviso una vuelta después.
3. **Un correo del banco no se pierde si la base del servidor se satura.** El «visto» del aviso y su borrador se guardan
   juntos, en una sola transacción: si la base se satura, no queda ninguno de los dos y la reentrega crea el borrador.
4. **La prueba de Siri tras un vaciado remoto deja de fallar a ratos.** Ahora afirma que las subcategorías del dueño no
   sobreviven, con una marca única, en vez de «vacío»: el snapshot vive en el App Group real del simulador, que otros
   procesos escriben.
5. **La oferta de Pro al final de Primeros pasos se ve entera en el iPhone SE.** En pantallas bajas y con texto normal, la
   oferta va justo debajo de «¡Listo por ahora!», antes de lo que quedó para después, y «Empezar mi mes gratis» se ve sin
   bajar. En los demás iPhone no cambia. Con texto grande se baja, como hasta ahora.
6. **El aviso de un correo creado en otro teléfono se limpia también en este.** El borrador del correo nace con el id del
   correo del servidor como identidad en la nube, que comparten los dos teléfonos. Al verlo pendiente, cada teléfono
   apunta su pareja y, al resolverlo allí, su aviso desaparece.
7. **La IA del correo del banco es gratis.** Comprobado en el código: proponer categoría y cuenta en el correo no pide Pro
   (la app no lo mira y el gateway lee para todos). Apple Pay con IA sigue siendo Pro. Ticket del aviso del banco y card
   del tablero ajustados.

## Qué se tocó

- `Yala/App/Logic/RobustezAvisosYCorreo/`: `TurnoDelAviso`, `CorreoCompartido`, `OfertaFinalEnPantallaBaja` (puras).
- `DraftDiscardUndoNotice.swift` (cierre por turno), `ScheduledPaymentDetailView.swift` (sin el rodeo),
  `SetupChecklistCard.swift` (oferta primero en pantalla baja), `AvisosDeBandeja.swift` (aprende la pareja del correo).
- Fuera de `toca:`, anotado: `BankEmailDraftService.swift` (una línea: el borrador del correo nace con `syncID` =
  `mailDraftId`), `gateway/test/finde23-cuenta-y-gateway.test.ts` (su saturación filtraba la sentencia que ahora va en
  un batch) y `qa/coverage-index.json` (obligatorio por el contrato del índice).
- Gateway: `src/mail/email.ts` y `src/mail/store.ts` (`isSeen`, `insertDraftOnce`).

## Pruebas

- Unitarias nuevas en `YalaTests/RobustezAvisosYCorreo/` (turno del aviso y su cableado, correo de otro teléfono, oferta en
  pantalla baja). `YalaTests` entero: 17.055 casos en 2.101 suites, en verde.
- `RemoteWipeSignalSurfacesTests`: 10 de 10 seguidas en verde; el mutante sin `clear()` en el borrado sale rojo.
- Gateway: `test/robustez-avisos-y-correo.test.ts` (5 casos: saturación que agota los reintentos y reentrega que crea
  el borrador, saturación pasajera, dos repartos cruzados, lo que no es movimiento, fallo del proveedor); el mutante con
  el «visto» al llegar tumba 4 de 5. Batería entera: 945 en verde, tipos limpios.
- Interfaz: `OfertaProMazoCentradoUITests` en el iPhone SE (3.ª gen) por UDID: roja antes («El botón cabe sin bajar»), verde
  después (botón en y 478–526, barra en 584). La del punto 2 la cubre
  `Finde23ProductoDecididoUITests#test_apuntar_dejaDeshacer_yDeshacerDevuelveLaFecha`.
- Gate: build 2/2; unit 315 casos en 61 suites; interfaz 15 clases (94 casos: 38 verdes, 54 saltados por diseño, 2 rojos
  por el simulador en «teclado físico»). Tras borrar el simulador, `PrimerosPasosPaso7UITests` verde y
  `UndoNoticePlacementUITests/test_panel_noticeSitsAtTheBottom` roja también con el componente de la base: queda como
  inestable en `tickets/backlog/2026-11-29-aviso-del-panel-se-queda-el-toque-del-mas.md`. Índice y CI local 31/31.

## Desplegado

| Dónde | Qué | Versión | Vuelta atrás |
|---|---|---|---|
| Gateway staging | la desplegada `20be812e` (reconstruida e idéntica) + solo `src/mail/{email,store}.ts` | `3ab71159` | `npx wrangler rollback 20be812e` |
| Gateway producción | la desplegada `355d70f5` (reconstruida e idéntica salvo rutas de `node_modules`) + los mismos dos ficheros | `e619041e` | `npx wrangler rollback 355d70f5-c0b9-4209-9f0d-254db570382e --env production` |

Tras desplegar, lo vivo de los dos es byte a byte el candidato (API `content/v2`). En el D1 real de staging se probó el SQL
del batch con un usuario ficticio (el primer borrador entra, el segundo reparto no crea nada) y se limpió. Producción:
`/healthz` 200, rutas sin JWT 401 y `wrangler tail` sin errores. El cambio de `notify.ts` del PR de Notificaciones sigue
sin desplegar en ningún entorno (no es de este lote).

## Device-QA (Jürgen, cuando pueda)

1. Dos teléfonos con la misma cuenta en la nube y el reenvío del banco puesto (Yala Dev contra staging). Reenvía un aviso:
   llega la notificación a los dos. Espera a que el borrador llegue al segundo teléfono y apruébalo allí. Esperado: la
   notificación desaparece del Centro de Notificaciones del segundo teléfono (y del primero al abrirlo).
2. Planificación › un pago › «Ya lo pagué» › «Apuntarlo ahora». Toca «Deshacer» en «Apuntaste …». Esperado: sale
   «Eliminaste … · Deshacer» y se queda sus cinco segundos.
