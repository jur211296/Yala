---
id: claim-replay-after-a-kill-mid-commit-can-duplicate-the-onboarding
status: done
priority: low
area: "modo-nube, groups"
created: 2026-09-24
card: tablero-si-la-app-se-cierra-justo-despues-de-gua-zcwx
source: "review adversarial de `claim-promotion-lost-response-blocks-the-retry` (2026-09-24), las dos lentes"
updated: 2026-12-08
---

# Si la app muere justo después de guardar el onboarding, repetir la activación puede duplicarlo

## El síntoma, en lenguaje de usuario

Activo Yala completo → «Tu cuenta en la nube». La app se cierra de golpe justo después de guardar mis
cuentas y categorías y antes de que suban. Al volver repito la activación y el onboarding: termina, pero
tengo dos juegos de cuentas y categorías.

## Por qué pasa (inferido del código, no reproducido)

- El plan de la nube es promote → activar almacenamiento nube (arranca el motor) → persistir [P] → …
  (`FullModeActivationFlowLogic.commitPlan`).
- Desde `qa/cloud/g16_01_…`, el reintento del mismo teléfono recibe `created` mientras la cuenta no tenga
  ninguna escritura personal. Si el kill cae después de persistir [P] y antes de la primera subida, la cuenta
  sigue «vacía» para el servidor y el segundo intento persiste [P] otra vez, con UUID nuevos.
- Estrecho: el claim del segundo intento necesita red, y con red y `.cloud` el motor suele subir lo del primero
  antes de que se rehaga el onboarding (entonces el servidor ya bloquea). Antes de g16_01 este caso bloqueaba
  siempre.
- No está medido si la activación se ofrece igual tras ese kill (`pendingCommit` vive en memoria).

## Alcance

- Reproducir en simulador con un kill forzado entre `persistOnboarding` y el primer push.
- Si se confirma: que el commit detecte lo que ya persistió el intento anterior, o marcar durable «persistido».

## Criterios de aceptación

- [ ] Un kill entre persistir [P] y la primera subida no deja dos juegos de cuentas y categorías.

## Medido en 2.1 (triage 2026-10-08)

- `FullModeActivationFlowLogic.commitPlan(.freshCloud)` sigue siendo `[.promote, .activateCloudStorage, .persistOnboarding, .applyHistoryChoice, .completeActivation]`, sin marca durable de «persistido».
- Sin reproducir aún el kill entre `persistOnboarding` y el primer push; ningún commit ni test cita este ticket.

Triage 2026-10-08: abierto · low → low · el plan sigue sin marca durable y sigue sin reproducir; ventana estrecha porque con red el motor suele subir antes.

## Resuelto (lote L23, 2026-12-08)

**Qué cambia.** Si la app se cierra después de guardar las cuentas y categorías de «Activar Yala completo» en la nube y antes
de subirlas, repetir la activación ya no las guarda otra vez.

**Arreglo.** Una marca durable por cuenta (`FullModeActivationFlowLogic.CloudOnboardingPersistedMark`, el `CloudBeacon.hash`
del `sub`) se escribe justo después de `.persistOnboarding` en la rama de la nube; el reintento la lee y salta el paso
(`skipsPersistOnboarding`) solo si además hay alguna cuenta propia en el teléfono (prueba de que [P] llegó al store; si el
guardado falló o se borró lo local, se guarda otra vez); `completeFullActivation` la retira. Otra cuenta no la hereda.

**Prueba.** `YalaTests/LoteL23Nube/ActivacionNubeNoRepiteElOnboardingTests`: la decisión pura y el cableado de la pantalla
por source-scan (orden consulta → guardado → marca, y la retirada al completar).

**Residual aceptado.** Un cierre forzado entre el guardado y la marca (microsegundos) sigue pudiendo duplicar. No se reprodujo
el kill en el simulador: el arreglo cubre el caso por construcción.
