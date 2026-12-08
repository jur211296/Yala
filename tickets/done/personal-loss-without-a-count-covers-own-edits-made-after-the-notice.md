---
id: personal-loss-without-a-count-covers-own-edits-made-after-the-notice
status: done
priority: low
area: "nube, sync, datos"
created: 2026-10-05
updated: 2026-12-08
card: tablero-en-la-nube-aceptar-perder-tus-cambios-cu-97j2
source: "medición del encargo `stuck-groups-loss-without-a-count-covers-own-edits-made-after-the-notice` (2026-10-05): el gemelo personal del mismo hueco"
---

# En la nube, aceptar perder tus cambios «sin cifra» se lleva también lo que apuntes después

## El problema, en lenguaje de usuario

Rarísimo: al cerrar sesión en la nube sin App Attest (o con la sesión caducada y probada), el teléfono no consigue leer qué
cambios tuyos quedaron sin preparar justo cuando enseña el aviso. El aviso «Exportar / Cerrar sesión y perderlos» sale sin
cifra. Si la persona acepta, y antes de que el cierre termine apunta otro movimiento que tampoco se prepara, ese movimiento
se va con el cierre sin que ningún aviso lo haya contado.

## Por qué pasa (medido leyendo el código el 2026-10-05)

- `CloudMigrationController.pendingPersonalLoss()` lee el History con `uncapturedPersonalChangeKeys()`, que da `nil` si no
  se pudo leer o no hay runtime.
- `CloudSignOutFlowLogic.personalUploadBlockDecision` devuelve `.offerLoss` sin mirar esa mitad, así que la oferta sale con
  `PersonalLoss(uncaptured: nil)` (cifra `Int.max`).
- Lo aceptado (`PersonalLossAcceptance(offer:)`) guarda `uncaptured: nil`, y `coversUncaptured` →
  `CloudSignOutFlowLogic.lossHalfCovers(accepted: nil, now:)` cubre cualquier cosa: la continuación del paso 1 y el recuento
  pegado al borrado (`residualUncapturedAllowsSignOut`) dejan pasar cambios nuevos.

Es el mismo hueco que se cerró para Grupos en `stuck-groups-loss-without-a-count-covers-own-edits-made-after-the-notice`
(decisión A de Jürgen: sin poder contar, el atasco sin salida). Allí no se tocó la mitad personal porque el encargo era de
Grupos. Diferencia a pesar: en lo personal el History se lee siempre, no solo con la captura atascada, así que un `nil` puede
salir también con el drain sano.

## Propuestas (decide Jürgen)

- **A.** Lo de Grupos: con el History sin leer, sin salida (el aviso de la subida, o el del drain atascado si lo está), hasta
  poder contar. Y lo aceptado sin leer deja de cubrir cambios nuevos.
- **B.** Ofrecerla igual, pero que lo aceptado sin leer solo cubra «nada nuevo» (relectura buena antes del borrado).
- **C.** Dejarlo: hacen falta un fallo de lectura en la oferta y un cambio apuntado justo después.

## Medido en 2.1 (triage 2026-10-08)

- `CloudSignOutFlowLogic.lossHalfCovers`: `guard let accepted else { return true }` sigue; el docblock de `groupsHistoryHalfCovers` dice que la mitad personal sigue así y remite a este ticket.
- El gemelo de Grupos se cerró con b48dafcea (decisión A del 2026-10-05); la mitad personal no se tocó.
- Recomendación: **A**, la misma regla que Grupos (sin poder contar, no se ofrece perder; lo aceptado sin leer deja de cubrir cambios nuevos). Tener dos reglas distintas para la misma pregunta es justo lo que `lossHalfCovers` quiso evitar. La prioridad es la que tendría con A.

Triage 2026-10-08: abierto · low → low · el hueco sigue (lossHalfCovers), pero exige un fallo de lectura del History en la oferta y un cambio sin preparar justo después; decisión pendiente, recomendada A.

## Resuelto (lote L23, 2026-12-08) — opción A

Jürgen aprobó la recomendación (A, la regla de Grupos) el 2026-12-08.

**Qué cambia.** Al cerrar sesión en la nube, si el teléfono no puede contar qué cambios tuyos se perderían, ya no ofrece
«Cerrar sesión y perderlos»: enseña el aviso del drain atascado (cerrar y abrir Yala, o actualizarla), sin salida, hasta poder
contar. Y una aceptación sin cifra de antes deja de cubrir lo apuntado después.

**Arreglo.** `CloudSignOutFlowLogic.personalUploadBlockDecision`: con `pending.uncaptured == nil` devuelve
`.block(shown: .personalCaptureUnfinished)`; sin sesión del dueño, `.block(shown: .cloudSessionExpired)`, que deja abierta
la puerta de volver a entrar. `PersonalLossAcceptance.coversUncaptured` pasa a `historyHalfCovers` (antes
`groupsHistoryHalfCovers`, renombrada: ya la usan las dos mitades). Texto reutilizado, ninguno nuevo.

**Pruebas.** `YalaTests/LoteL23Nube/PerdidaPersonalSinCifraTests` (con control: con la cifra leída, la salida sigue). Se
ajustaron tres aserciones de `CloudPersonalAttestSignOutTests` que fijaban la regla vieja.
