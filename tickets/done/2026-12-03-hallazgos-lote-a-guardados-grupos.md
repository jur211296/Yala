---
id: 2026-12-03-hallazgos-lote-a-guardados-grupos
status: done
priority: medium
area: groups
created: 2026-12-03
updated: 2026-12-03
source: hallazgos de cierres aprobados por Jürgen el 3-dic para 2.3.1 (card tablero-hallazgos-de-cierres-lote-a-guardados-qu-1mja; el punto que queda fuera: tickets/backlog/2026-12-03-bandeja-dejar-para-despues-pierde-el-grupo.md)
---

# Lote A de hallazgos de 2.3.1: guardados que pierden o ensucian datos en Grupos y la Bandeja

## Qué cambia para quien usa Yala

- **Editar un gasto de grupo cuyo guardado falla ya no lo cambia después a escondidas.** Antes, la app decía «no se
  pudo guardar», pero el importe y el reparto nuevos se quedaban esperando, y el siguiente guardado de cualquier otra cosa
  los escribía. Ahora el gasto queda como estaba.
- **Borrar un gasto o un pago de grupo cuyo guardado falla ya no deja nada a medias.** Antes, el movimiento de tus
  cuentas ya se había ido y el gasto (o el pago) desaparecía más tarde, con el siguiente guardado. Ahora, si falla, todo
  sigue en su sitio; si sale bien, se va todo como siempre.
- **Añadir un saldo inicial sobre dos viejos de la misma pareja pregunta por los dos.** La pregunta de «Reemplazar»
  nombraba solo el más antiguo, y al confirmar se reemplazaban los dos. Lo mismo en el asistente de Yala IA.
- **La hoja de voz con varios registros pasa a grande sola**, como la de la foto: a media altura se veía una fila.
- **Quitar a un miembro en un grupo de la nube comprueba en el teléfono antes de pedírselo al servidor** (no puedes
  quitarte a ti, ni al dueño, ni a alguien de otro grupo). Hoy la pantalla de miembros ya no lo ofrecía; esto lo blinda.
- **Una prueba de «Apuntar pago» ya no deja la marca de sesión privada en el simulador**, que contaminaba a las
  pruebas siguientes.

## Hallazgos y resultado

| Hallazgo | Resultado |
|---|---|
| h-4f168627b7 · «Dejar para después» con grupo no guarda el grupo | Fuera, con card propia: pide un campo nuevo sincronizado (despliegue de esquema de iCloud) |
| Guardado fallido al editar o borrar un gasto, y al borrar un pago de grupo | Arreglado (`updateExpense`, `deleteExpense`/`removeOpeningBalance`, `deleteSettlement`) |
| h-ccbb43d7c5 · la pregunta de «Reemplazar» enseña solo el más antiguo | Arreglado (formulario y asistente del chat) |
| h-8e4d4771d2 · la hoja de voz con varios no pasa a grande | Arreglado: se aplica la decisión 80 de la foto a la voz |
| h-ab9ae097e2 · la prueba de «Apuntar pago» escribe la marca de sesión | Arreglado (`.privateSessionCellPinned`) |
| h-7e12bb881c · quitar miembro: la orden al servidor antes de la guarda local | Arreglado; sin camino real hoy |

## Cómo se arregló

- `GroupExpenseService`: editar, borrar gasto y borrar pago guardan antes lo pendiente del contexto, hacen su cambio en
  un solo guardado y, si falla, `rollback()` (molde de `convertPersonalTransaction`). Los borrados guardan el gasto o el
  pago ANTES de des-puentear: el des-puente guarda el contexto entero y con el orden de antes dejaba el movimiento
  personal borrado aunque el gasto siguiera. Nueva consulta `openingBalancesThatAddingWouldReplace`.
- `GroupService.removeMember`: las guardas locales (`validateMemberRemoval`) van antes del RPC.
- `VoiceRecordingView`: `growsSheetToLarge` con varios en revisión, como `ImageSelectionView`.
- Pruebas: `YalaTests/HallazgosLoteAGuardadosGrupos/` (11 casos), `YalaUITests/HallazgosLoteAGuardadosGrupos/` (2
  casos, con capturas), `SettlementRetryDuplicateTests` aislada.
