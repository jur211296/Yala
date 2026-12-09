---
id: born-cloud-sign-up-over-mirror-imported-rows-skips-the-corpus-check
status: done
priority: low
area: "modo-nube, onboarding"
created: 2026-09-29
card: tablero-crear-una-cuenta-nueva-en-la-nube-puede-t8vf
source: "review adversarial de `groups-invite-neutral-gate-has-no-way-out-when-the-exit-cell-cannot-wipe` (2026-09-29), lente de datos cruzados. INFERIDO: medir antes de trabajarlo"
updated: 2026-12-09
---

# El alta nacida en la nube no mira si el espejo ya bajó filas del Apple ID

## Lo que dijo la lente (inferido, confianza baja)

`WelcomeCloudSignInView.runBornCloudFlow` escribe el par `.cloud` (`BornCloudSignUpService.activateBornCloudStorage`)
sin consultar `hasLocalDataNow`. Si el mount de ese proceso ya llevaba el espejo, sale por el terminal `.relaunch`; al
reabrir, el store monta `.cloudMirrorOff`, con el onboarding sin terminar y **con las filas que el espejo importó del
Apple ID del teléfono**. El motor las subiría a la cuenta nueva: el corpus de quien es dueño del Apple ID, en la cuenta
de la nube de otra persona.

No lo causa el arreglo del invitado; ese solo deja que una invitación siga encima, y el grupo va a la cuenta de la
sesión activa, no a un iCloud.

## Medir primero

1. ¿Puede llegar el alta nacida en la nube con filas importadas? (Las puertas del Welcome —`WelcomePrivateICloudGate`,
   el guard cross-cuenta— pueden cortarlo antes.)
2. Si llega, ¿qué sube el motor en el primer arranque `.cloud`?

## Cómo se sabe que está bien

Un alta nacida en la nube nunca sube filas que no escribió esa persona.

## Medido en 2.1 (triage 2026-10-08)

- `WelcomeCloudSignInView.runBornCloudFlow` sigue llamando a `service.activateBornCloudStorage(mountedDecision:context:)` en `.activateStorageAndRelaunch` sin mirar antes si el store tiene filas importadas; ningún commit desde el 2026-09-29 añade esa comprobación.
- Sigue sin medir si se llega ahí con el espejo ya montado y filas importadas. Si la medida lo confirma, sube a `very-high`: es el corpus de otra persona en una cuenta ajena.

Triage 2026-10-08: abierto · low → low · el chequeo de corpus sigue sin existir, pero el camino es inferido con confianza baja y las puertas del Welcome pueden cortarlo; medir antes.

## Medido en el lote L23 (2026-12-08) — queda con opciones

**Lo que el código confirma.** El camino existe: la puerta que deja iCloud aparte antes de firmar
(`WelcomeCloudSignInView.leavesICloudAsideInsteadOfSigningIn`) excluye el alta a propósito (`if case .bornCloud … return
false`, «nunca en el alta (no adopta)»); `BornCloudSignUpService.activateBornCloudStorage` arma `.cloud` sin mirar el corpus
y, con el espejo montado, sale por `.relaunch`; y en el alta no hay `fastForwardHistoryBaseline`, así que el primer drain sin
cursor (relectura completa del History) traduciría también lo que el espejo importó. **Lo que no está medido** es si se
llega al alta con el espejo montado y filas importadas: el Welcome de una instalación nueva monta neutro, y las otras entradas
(«Crear otra cuenta», la del aviso tardío) no se reprodujeron en el simulador en este lote.

**Opciones (decide Jürgen):**
- **A (recomendada).** Que el alta pase también por «dejar iCloud aparte antes de firmar»: quitar la exclusión de `.bornCloud`
  en `leavesICloudAsideInsteadOfSigningIn`. Reusa una pantalla que ya existe; no pide texto nuevo.
- **B.** En el alta con espejo y datos, adelantar el baseline del History antes de armar: lo local se queda sin subir. Deja
  datos visibles que la nube no tiene.
- **C.** Asumirlo hasta reproducirlo.

Por qué no se tocó: es una decisión de qué ve la persona en el alta, y sin la reproducción no se sabe si alguien llega ahí.

## Cerrado (2026-12-09) — opción A

Decisión de Jürgen del 2026-12-09: opción A. Lote `2026-12-09-decisiones-nube-reloj-alta-cruce-2-4`.

- `leavesICloudAsideInsteadOfSigningIn` ya no excluye el alta. Quitar la línea no bastaba: el alta nunca llamaba a la
  comprobación. Ahora la consultan las dos entradas del alta: los botones «Registrarse con Apple» y «Crear cuenta con
  Google», ANTES del consentimiento (si no, se pediría dos veces, antes y después de reabrir), y `runBornCloudFlow`
  antes de abrir la hoja de inicio de sesión (cubre el consentimiento ya aceptado de `switchToSignUp` y «Reintentar»).
- Con datos del iCloud privado y copia en iCloud, el alta deja esos datos en iCloud, pide reabrir y vuelve por el acceso
  único con el mismo método; con la cuenta que no existe, ese acceso ofrece «Vamos a crear tu cuenta». Ningún texto nuevo.
  Matiz aceptado: la pantalla de la puerta dice «dejando el dispositivo listo para entrar a tu cuenta» también en el alta.
- Sin datos en el teléfono, el alta sigue igual.
- Pruebas: `YalaTests/LoteDecisionesNube/AltaConDatosDeICloudTests.swift` (la lógica, incluida «alta sin datos: sigue
  igual», y el cableado de las dos entradas) y `WelcomeOtherAccountTests` (la exclusión ya no existe). Cuatro mutantes
  del cableado, los cuatro muertos.
- Visto en el simulador con datos sembrados y el espejo fingido (`-uitest-groups-gate-mirror-live`): antes, «Registrarse
  con Apple» abría el consentimiento y seguía a la firma; ahora abre la puerta que deja iCloud aparte. Capturas en el PR
  del lote.

**Lo que sigue sin medir:** si una persona llega de verdad al alta con el espejo montado y filas importadas (el Welcome de
una instalación nueva monta neutro). El arreglo cierra el camino tanto si se llega como si no.

