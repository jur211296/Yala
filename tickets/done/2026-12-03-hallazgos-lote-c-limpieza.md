---
id: 2026-12-03-hallazgos-lote-c-limpieza
status: done
priority: medium
area: tooling
created: 2026-12-03
updated: 2026-12-03
source: hallazgos de cierres aprobados por Jürgen el 3-dic para 2.3.1 (card tablero-hallazgos-de-cierres-lote-c-limpieza-tec-4m4l; el punto que queda fuera: tickets/backlog/2026-12-03-insertar-en-cuenta-grande-reescribe-la-lista-inversa.md)
---

# Lote C de hallazgos de 2.3.1: limpieza técnica

Sin cambio visible para quien usa Yala.

## Hallazgos y resultado

| Hallazgo | Resultado |
|---|---|
| h-0a040224d4 · el índice de tickets no cuadra con el disco | Arreglado: 16 tickets sin fila, 2 filas de tickets que ya no existen y un separador `\|---\|` en mitad de la tabla que dejaba el encabezado en 247 con 1.639 filas. Nuevo `scripts/indice_tickets.py` (comprueba / `--apply`) y su banco |
| h-657193216d · la hoja vieja de configuración de línea no se abre | Ya resuelto: `CashFlowLineConfigSheet` se retiró con «cambiar el límite de una línea» (commit 850c4dd30); lo fija `FlujoCambiarLimiteTextosTests` |
| Vista de import sin uso | Arreglado: `ImportResultOverlay` (58 líneas, cero usos en app, tests, widgets y extensiones) se borró |
| h-c0159006ea · avisos de concurrencia en `GroupsSaveSyncTrigger` | Arreglado: eran cinco, no dos. `GroupsBackgroundTaskID` es `nonisolated`; `Begin`/`End` van en el actor principal y el expiration tiene el tipo de UIKit |
| h-d10966a516 · `AmountCurrencyNotice` fuera del actor principal | Arreglado: el aviso y su foto son `nonisolated` |
| h-087a4b4461 · el widget copia el criterio de ícono de los pagos | Arreglado: `WidgetDataCache` llama a `ScheduledPaymentsViewModel.paymentDisplayProperties(for:)` |
| h-1e9ece9850 · insertar en una cuenta con 20.000 cuesta 0,27 s | Confirmado (0,27 s medidos), fuera con card: toca la relación movimiento-cuenta |

## Pruebas

- `YalaTests/HallazgosLoteCLimpieza/`: valores comparados fuera del actor principal y cableado (criterio común de
  ícono, aislamiento, vista retirada).
- `bash scripts/indice_tickets_test.sh`: el script en un repo temporal y el índice real cuadrado.
- Compilación de Yala Dev + tests antes y después: los avisos de esos dos ficheros desaparecen y no aparece ninguno nuevo.

## Encontrado y no tocado

- Los textos `L10n.Import.completed`, `importError` y `continueBtn` solo los usaba la vista borrada.
- La misma familia de avisos (conformidad aislada usada fuera del actor principal) sigue en otros tipos que usan las
  pruebas: `ChatAttachment`, `ChatTransactionDraft`, `PendingJoinEntry`, `OnboardingAccountChoice`,
  `CloudSessionSignOut.Phase` y `CompleteAccountAdoptPending.ttl`.
