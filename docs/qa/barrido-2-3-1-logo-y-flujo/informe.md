# Barrido de QA de 2.3.1 con el logo y Flujo de caja dentro

<!-- guion-check:inicio -->
> ✅ **Nada fuera:** los 18 de `tickets/qa/` y las cards «in qa» del tablero salen en el guion · comprobado el 2026-12-06 con `qa/scripts/guion-tanda-check.py`.
<!-- guion-check:fin -->

Hecho el 6-dic-2026, de 19:30 a 20:30 (Lima), en la Max. La base es `origin/2.3.1` con los dos arreglos que esperaba
este barrido: **Flujo de caja, el mes que no cuadra** (PR #1358, mergeado a las 19:48) y **el logo del catálogo en
Modo Nube** (PR #1359, mergeado a las 20:11). Yala Dev en el simulador (iPhone 17 Pro, iOS 27.2). El TestFlight del iPhone 14 no se abrió.

Resumen visual: https://claude.ai/artifact/Mi1h55Toeg8UC3bng8pRaB

**La subida final puede seguir: sí.** Lo nuevo desde el barrido anterior no rompió ningún flujo: Flujo de caja cuadra
al céntimo, el logo elegido a mano se queda, la Bandeja guarda el grupo de «Dejar para después» y el recorrido crítico
(registrar, editar, borrar, presupuestos y pagos) cuadra en todas las pantallas. El único hallazgo es de tamaño de texto,
de gravedad baja y anterior a 2.3.1.

## Resumen

- 2 cards «in qa» de 2.3.1 revisadas, las 2 pasadas a done.
- 13 tickets de `tickets/qa/` revisados: ninguno cambió desde el barrido anterior y siguen fuera del `toca:`.
- 21 pasos probados en el simulador, 12 XCUITest en verde (uno nuevo) y un pase de estrés corto.
- 0 pruebas en el iPhone 14: nada de lo nuevo está en la build 3, y lo de la build 3 ya lo cubrió el barrido anterior.
- 1 hallazgo nuevo, de gravedad baja, que no frena la subida.
- 1 prueba para Jürgen que depende del despliegue de Dan (el cruce del logo entre dos teléfonos).
- Ninguna pregunta de visto bueno nueva.

Tiempo total: ~1 h. Pruebas de interfaz: 7 min 47 s de los 30 del tope.

## Qué entró desde el barrido anterior

| PR | Qué cambia para quien usa Yala | Cómo se cubrió aquí |
|---|---|---|
| #1350 | TestFlight 2.3.1 (3), solo notas y versión | — |
| #1351 | El lunes pagado tarde no se come el jueves; una sola renovación de sesión | Sus pruebas unitarias y mutantes (§2 caso 2: depende del día y de una carrera) |
| #1352 | Cambiar de pestaña sin repintar lo oculto; Flujo de caja, Planificación y Estadísticas más fluidos | Recorrido del simulador (pasos 1 a 21) |
| #1353 | Guía de novedades republicada | No toca la app |
| #1354 | Los 3 commits de 2.4 (docs y prueba de recarga) | No toca la app |
| #1355 | Presupuesto que aún no cuenta, widget de pagos y Configurar Panel | `ClaridadSaludYPagosUITests` 2/2 y pasos 15-16 |
| #1356 | La Bandeja busca el movimiento del banco al abrirla desde la notificación | `BandejaDesdeNotificacionUITests` 2/2 |
| #1357 | Sentry sin vigilante de cuelgues ni registro de toques | Sin cambio visible; el recorrido no tuvo cierres |
| #1358 | Flujo de caja: el mes cuadra, la línea libre no se come los fijos, un fijo apagado se queda apagado | Pasos 1-3 y 12 |
| #1359 | El logo del catálogo elegido a mano viaja en Modo Nube | Pasos 4-7; el cruce entre teléfonos, para Jürgen |

## Qué se probó

### Simulador: Yala Dev con la semilla realista

Cada paso comprueba que las cifras cuadran entre pantallas.

| # | Paso | Resultado | Captura |
|---|---|---|---|
| 1 | Flujo de caja, noviembre (cerrado) | 90.978,48 + 11.885,50 − 7.972,00 + 83,70 = 94.975,68: cuadra, y «Empezaste con» de diciembre es ese mismo saldo | `capturas/sim-01-flujo-noviembre-cuadra.jpg` |
| 2 | Flujo de caja, diciembre (en curso) | 94.975,68 + 9.524,90 + 2.194,72 − 3.705,00 − 5.068,22 − 592,03 = 97.330,05: cuadra. Los −592,03 son la partida que midió el PR #1358 (todo tipo de cambio) | `capturas/sim-02-flujo-diciembre-cuadra.jpg` |
| 3 | Línea libre «Otros gastos» de S/ 300 | Enero baja exactamente 300 y febrero 600. Con esta semilla «Gastos no considerados» de enero está en 0, así que este paso no distingue el arreglo: lo fijan las 11 pruebas unitarias del PR #1358 y sus mutantes | `capturas/sim-03-flujo-enero-linea-libre.jpg` |
| 4 | Pago «Teléfono» › Editar › Logo › buscar «Movistar» › Guardar | La fila enseña el logo de Movistar | `capturas/sim-04-pago-logo-elegido-a-mano.jpg` |
| 5 | Mandar Yala 20 s al fondo y volver | La pantalla sigue igual, con el logo | — |
| 6 | Cerrar la app y reabrir sin borrar datos | El logo sigue | — |
| 7 | Cambiar de pestaña Panel ↔ Planificación ↔ Más ↔ Registros | Sin pantallas a medio pintar ni cifras viejas | — |
| 8 | Registrar un gasto de S/ 50 en Restaurantes, Cuenta Principal | Saldo 100.203,55 → 100.153,55; Cuenta Principal 1.510 → 1.460 | — |
| 9 | Presupuestos tras el gasto | Comidas fuera 648 → 698 | — |
| 10 | Flujo de caja tras el gasto | «Salió» 3.705 → 3.755 y «Falta salir» baja 50; la partida sigue en −592,03 y el mes cuadra | — |
| 11 | Registros | Diciembre −3.755,00, igual que Flujo de caja | — |
| 12 | Editar el gasto a S/ 80 | Registros −3.785,00 y saldo 100.123,55 | — |
| 13 | Borrar el gasto (con su aviso de deshacer) | Saldo 100.203,55, diciembre −3.705,00 y Comidas fuera 648: todo vuelve a la partida | — |
| 14 | «Ya lo pagué» en Teléfono › Apuntar S/ 60 | «Te falta pagar» 403 → 343, «Pagaste 60 de 403»; el pago pasa a enero | — |
| 15 | Salud financiera tras el pago | Cuidado personal 382 → 442, igual que en Presupuestos | `capturas/sim-05-salud-financiera-tras-pago.jpg` |
| 16 | Presupuestos tras el pago | Cuidado personal 442 de 800 | — |

### Simulador: la Bandeja con un grupo (semilla grupos-invitado)

| # | Paso | Resultado | Captura |
|---|---|---|---|
| 17 | Borrador «Almuerzo equipo» › Compartido › «Viaje a Cusco» › «Dejar para después» | Vuelve a la Bandeja; «Guardar los 2 listos» desaparece, porque un borrador con grupo no se guarda de golpe | — |
| 18 | Reabrir el borrador | Vuelve con «Viaje a Cusco» | `capturas/sim-06-bandeja-vuelve-con-el-grupo.jpg` |
| 19 | Cerrar la app, reabrir sin borrar datos y abrir el borrador | Sigue con «Viaje a Cusco» | — |

### Pruebas de interfaz de lo nuevo

En el árbol de `origin/2.3.1` con los dos PR dentro, scheme Yala Dev, 12 de 12 en verde (7 min 47 s):

- `BandejaDejarParaDespuesConGrupoUITests` (nueva, en `YalaUITests/BarridoQA231LogoYFlujo/`): los pasos 17-19.
- `ClaridadSaludYPagosUITests` (2), `BandejaDesdeNotificacionUITests` (2), `FlujoDetalleMesUITests` (2),
  `PagoLogoPropioUITests` (2) y `MerchantLogosUITests` (3).

La suite completa de interfaz no se corrió: tarda varias horas y el tope de la sesión es de 30 min. La cubre el CI.

### Pase de estrés (corto)

Texto de accesibilidad al máximo y modo oscuro en el iPhone 17 Pro, con la semilla realista:

| # | Pantalla | Resultado | Captura |
|---|---|---|---|
| 20 | Panel | La tarjeta «Tu salud financiera» parte la palabra: hallazgo H1 | `capturas/estres-01-panel-ax-max-oscuro.jpg` |
| 21 | Hoja de Salud financiera y Flujo de caja | Se leen enteras | — |

El iPhone más pequeño no se montó: el pase de este barrido no cambia la app, y los tamaños de texto, por criterio de
Jürgen, no frenan la subida.

### Despliegue, medido en solo lectura

| Pieza | Estado el 6-dic, 19:35 |
|---|---|
| iCloud Production, `CD_InboxDraft.CD_chosenGroupID` (la Bandeja con grupo) | Desplegado: está en los esquemas de Production de `yala` y `yala.dev`, y `pendingProductionDeploy` está vacío |
| Gateway de staging y de producción | Manifiesto v13: el grupo de la Bandeja ya viaja por la nube |
| Columna del logo (`g41_01`) y Worker v14 | **Sin desplegar**: los dos gateways siguen en v13, así que el logo elegido a mano aún no viaja en Modo Nube. Es del despliegue de Dan, no frena la subida: la app declara la versión más baja y todo sigue como hoy. `g41_01-remote.sh staging state` no se pudo correr en la Max (falta el token de gestión de Supabase); el manifiesto del gateway basta para saberlo |

## Hallazgos

### H1 · Con texto al máximo, la tarjeta «Tu salud financiera» del Panel parte la palabra

Card `tablero-con-texto-al-maximo-la-tarjeta-tu-salud-a00s`, backlog de 2.3.1, cierre autónomo. Gravedad baja.
**No frena la subida.** Con el texto de accesibilidad más grande, la tarjeta deja el texto en una columna estrecha junto
al anillo y lo corta en sílabas («finan-ciera»). No viene de 2.3.1: `FinancialScoreCompactCard.swift` no cambia desde
antes del 20-nov. Detalle en `tickets/backlog/2026-12-06-barrido-qa-2-3-1-logo-y-flujo.md`.

## Para Jürgen

### Cruce del logo entre dos teléfonos (después del despliegue de Dan)

No bloquea la subida. Solo se puede probar cuando Dan despliegue la columna `g41_01` y el Worker v14 (pasos en el PR
#1359 y en `docs/RUNBOOK-staging-ddl.md`). Dos teléfonos con Yala Dev, la misma cuenta de pruebas y Modo Nube; ~5 min:

1. Comprueba el despliegue: `curl -s -A yala https://yala-gateway-staging.misty-surf-6866.workers.dev/config` tiene
   que decir `"manifestVersion":14`.
2. En el teléfono A: Planificación › Pagos planificados › un pago › lápiz (Editar) › Logo › busca «Movistar» › elígelo
   › Guardar.
3. En el teléfono B: abre Yala y ve a Planificación › Pagos planificados. El mismo pago enseña el logo de Movistar.
4. En el teléfono B: Editar › Logo › «Sin logo» › Guardar.
5. En el teléfono A: el pago queda sin logo, y no vuelve el automático.

### Para la verificación después de la subida (TestFlight en el iPhone 14)

Nada de esto está en la build 3, por eso no se probó hoy en el teléfono. Va a la sesión de verificación:

- Tocar la notificación de un movimiento del banco con la app cerrada: la Bandeja dice «Buscando el movimiento del
  banco…» y lo abre al llegar.
- El widget de pagos de la pantalla de inicio con un pago dentro de los próximos días.
- Flujo de caja con la cuenta real: el mes en curso cuadra («Empezaste con» + «Entró» − «Salió» ± «Ajustes de saldo»).

## Lo que pasó a done

| Card o ticket | Motivo | Evidencia |
|---|---|---|
| Bandeja «Dejar para después» con un grupo (`8ump`) | El despliegue ya está hecho y el flujo pasa en el simulador, también tras reabrir la app. Lo fija una prueba de interfaz nueva | `capturas/sim-06-bandeja-vuelve-con-el-grupo.jpg`, `BandejaDejarParaDespuesConGrupoUITests` |
| Tirones 2.3.1 · 8 (`hj64`) | Lo pendiente (qué se apaga de Sentry) entró con el PR #1357. El recorrido del simulador no tuvo pantallas a medio pintar y las cifras cuadran tras cada cambio. La fluidez se midió en el iPhone 14 en su PR | Pasos 1-21 |

## Lo que se queda y por qué

Los tickets de `tickets/qa/` no cambiaron desde el barrido anterior (`docs/qa/barrido-2-3-1-tras-tirones/tanda.md`) y
mover tickets queda fuera del `toca:` de este encargo.

| Card o ticket | Qué lo retiene |
|---|---|
| `2026-12-04-tirones-registros-y-panel-2-3-1` | Lo cubre la sesión de verificación en TestFlight; su card ya está en done |
| `2026-12-02-fluidez-panel-y-scroll` | Visto bueno de la percepción de Jürgen con sus datos (§2.6) |
| `2026-12-03-legal-y-privacidad-2-3-1` | Pide un pago real con Apple Pay: no se hace en el iPhone de pruebas |
| `2026-12-03-solo-gastos-lote-d-fuera-de-pantalla` | Ya se cerró en el barrido del 4-dic; lo mueve a `done/` la siguiente sesión que toque `tickets/` |
| `scheduled-payments-show-subscription-logos`, `new-record-suggests-previous-descriptions`, `insights-small-recurring-spending-card` | Visto bueno de diseño (§2.6) |
| `onboarding-sigue-los-estilos-del-resto-de-la-app`, `siri-free-users-on-device-model-awaits-decision`, `own-telemetry-panel-by-sections` | Decisiones de Jürgen que cada ticket lista |
| `2026-11-21-ia-ampliada-produccion-navegadores-publicada`, `2026-11-22-cuenta-limite-tarjeta-campo-sincronizado` | Despliegue de producción de Dan; el segundo pide además dos equipos |
| `cloud-activation-time-is-unmeasured-between-the-claim-and-the-cutover`, tokens de IA por función (`tablero-no-se-guarda-cuantos-tokens-gasta-cada-f-3z6j`) | Medición con datos de producción; no es una prueba de la app |
| Goldens del gateway (`tablero-los-goldens-del-gateway-hacen-en-serie-l-j93f`), conector MCP en producción (`tablero-endurecer-el-conector-mcp-en-produccion-pv2l`) | Despliegue o credenciales de Dan, en la 2.4 |
| Mezcla de los reels (`tablero-mezcla-con-voz-de-los-reels-ig-semana-3-vfsf`), Yala web en producción (`tablero-yala-web-probar-a-entrar-en-produccion-c-yzxs`) | Marketing y web de la 2.4; no se prueban en la app |
| Flujo de caja: cómo se enseña la partida del mes (card en «espera decisión») | Decisión de Jürgen en el artifact del PR #1358; no frena la subida, la pantalla enseña la misma cifra que hoy |
