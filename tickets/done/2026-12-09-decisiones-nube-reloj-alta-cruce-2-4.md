---
id: 2026-12-09-decisiones-nube-reloj-alta-cruce-2-4
status: done
priority: medium
area: "modo-nube, sync, onboarding, backend"
created: 2026-12-09
updated: 2026-12-09
card: tablero-con-la-hora-del-iphone-atrasada-tu-edici-6wpl
source: "Encargo «Nube 2.4: hora atrasada, alta nacida en la nube con datos ajenos y cruce de dos teléfonos (opción A de cada una)». Decisión de Jürgen del 2026-12-09: «2 lo recomendado hazlo y encolalo»."
---

# Nube 2.4 · hora atrasada, alta con datos de iCloud y dos teléfonos que se cruzan

## Qué cambia para la persona

- **Con la hora del iPhone atrasada**, editar un gasto que ya viste ya no se pierde: tu cambio sale por encima del que
  bajaste y gana en el servidor (ticket `phone-with-the-clock-behind-loses-after-seeing-the-row`).
- **Crear una cuenta nueva en la nube en un teléfono con datos del iCloud privado** deja esos datos en iCloud antes de
  firmar, igual que entrar; tras reabrir, «Vamos a crear tu cuenta». Lo de ese iCloud ya no puede acabar en la cuenta
  nueva (ticket `born-cloud-sign-up-over-mirror-imported-rows-skips-the-corpus-check`).
- **Dos teléfonos que se cruzan en el servidor** en el último paso de la activación: el segundo en escribir vuelve a
  mirar la fila. Nadie toma el relevo de una activación ya terminada ni la cierra siendo un líder desplazado (ticket
  `claim-takeover-races-the-leader-cutover-without-cas`). **Vale cuando Dan aplique `g42_01`.**

## Dónde

- Pieza 1: `HLC.swift`, `CloudSyncEngine.loadClock` y comentarios en los tres pulls. Pruebas: `YalaTests/LoteDecisionesNube/RelojAtrasadoTests.swift`, `ClockAheadServerCapTests`.
- Pieza 2: `WelcomeCloudSignInView.swift`. Pruebas: `YalaTests/LoteDecisionesNube/AltaConDatosDeICloudTests.swift`, `WelcomeOtherAccountTests`.
- Pieza 3: `qa/cloud/g42_01_claim_and_cutover_cas.sql`, `g42_01_rollback.sql` y `g42_01-remote.sh`.

## Qué se probó

- Pruebas unitarias nuevas y ajustadas de las piezas 1 y 2: 87 casos en 14 suites, en verde.
- Suite `YalaTests` completa: 18.376 casos en 2.358 suites, en verde. Gate: build 2/2, 875 casos en las 98 suites del
  alcance, interfaz de lo tocado 73 casos en 18 clases (13 de capturas saltados, 0 fallos), CI local 38/38.
- Revisor con checklist: `hlc-sendlocal-y-orden-de-subida` cumple, `puente-materializa-lo-que-llega` no aplica; 0 hallazgos.
- Mutantes: pieza 1, 4 de 4 muertos (la guarda devuelta a `observePulled`, `send` solo contra la hora de pared,
  `loadClock` sin la referencia, la referencia sin apuntar); pieza 2, 4 de 4 (la exclusión del alta de vuelta, los
  botones sin la comprobación, el flujo sin ella, la comprobación después de firmar); pieza 3, 5 de 5 en el banco local.
- Simulador, pieza 2: con datos sembrados y el espejo fingido, «Registrarse con Apple» abría el consentimiento (antes) y
  ahora abre la puerta que deja iCloud aparte (después).
- Banco local de la pieza 3 (Postgres 17, dos sesiones con `pg_sleep`): sin `g42_01` se reproducen los tres cruces; con
  ella se resuelven.

## Qué quedó fuera

- **Aplicar `g42_01`** en staging y producción: lo hace Dan. Hasta entonces la pieza 3 no vale, y su ticket
  (`claim-takeover-races-the-leader-cutover-without-cas`) queda en `blocked`.
- **La sonda a staging con `test@yala-app.pe`**: sin su contraseña no hay sesión, y no se buscó.
- **El final de la puerta en la pieza 2** («reabre Yala» y «Vamos a crear tu cuenta»): el simulador no tiene iCloud y la
  puerta se queda esperando la subida. Se ve en un iPhone.
- **Una prueba de interfaz nueva para el alta con datos**: `YalaUITests/` no estaba en el `toca:`. Lo cubren los escaneos
  del cableado y las capturas.

## Encontrado

- `.claude/rules/swiftdata-cloudkit.md:586-599` sigue diciendo que lo que baja se integra «con la guarda de deriva» y que
  un teléfono atrasado más de 4 min no integra. Desde este lote contradice al código, y una sesión que la obedezca
  volvería a poner la guarda. No se tocó (D6: fuera del `toca:` y con otra sesión en paralelo); queda en una card.
