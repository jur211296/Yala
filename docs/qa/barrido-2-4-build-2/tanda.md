# Tanda para Jürgen · 2.4 build 2 (barrido del 13-dic-2026)

<!-- guion-check:inicio -->
> ✅ **Nada fuera:** los 16 de `tickets/qa/` y las cards «in qa» del tablero salen en el guion · comprobado el 2026-12-13 con `qa/scripts/guion-tanda-check.py`.
<!-- guion-check:fin -->

Lo que el simulador y las pruebas no cierran. Todo va **después de la subida**, con la build 2.4 (2) ya en el iPhone 14.
Nada de esto bloquea la subida. Unos 15 minutos en total.

**Antes de todo:** el 13-dic una build de desarrollo pisó por error la Yala de TestFlight del iPhone 14; se reinstaló la
2.4 (1) desde TestFlight aceptando el aviso «Podrías perder los datos de la app», sin abrirla. Al abrirla la primera
vez, comprueba que tu cuenta carga sus datos.

## 1 · Humo de la Live Activity con un pago real (TestFlight, iPhone 14, cuenta real) — 5 min

Por qué no se cerró en el barrido: un pago real de Apple Pay y la isla dinámica no se montan en el simulador. Solo tiene
sentido si la build 2 lleva la identidad (#1465 y #1466 mergeados; hoy los frena el rojo del gateway, card YAL-427).

1. Con Yala cerrada, paga algo pequeño con Apple Pay.
2. Pantalla bloqueada: la tarjeta es índigo, con el logo «yala», «Registramos tu gasto», el monto arriba a la derecha y
   tu cuenta y categoría en las píldoras. Si falta algo, la píldora ámbar dice «Falta la cuenta» o «Falta la categoría» y
   el botón es «Aprobar en Yala».
3. Desbloquea y mira la isla: logo a la izquierda y el monto sin «S/» a la derecha. Mantenla pulsada: logo y monto entero.
4. Toca «Guardar» en la tarjeta: pasa a «Guardado» con «Deshacer», y el gasto ya no está pendiente en la Bandeja.
5. Si no la tocas, la tarjeta se va sola a los 5 minutos y queda la notificación de siempre.

## 2 · Cuotas editadas entre dos teléfonos (Yala Dev, staging) — 10 min

Por qué se queda: sincronización entre dos aparatos (grave si falla) y el barrido no tiene la contraseña de
`test@yala-app.pe`, así que no pudo montar dos sesiones. Hace falta: dos aparatos con Yala Dev y la cuenta
`test@yala-app.pe` en modo Nube.

1. En el primero: Planificación › Cuotas › «Registrar compra en cuotas». Descripción `PRUEBA-tele`, monto 1200, una
   tarjeta de prueba, 6 cuotas. Guarda.
2. En el segundo: Planificación › Cuotas. Sale `PRUEBA-tele` con 6 cuotas de 200.
3. En el segundo, ábrela, «Editar», pon 12 cuotas y guarda.
4. En el primero: 12 cuotas de 100, y la «Primera cuota» es la misma que tenía al crearla.
5. Borra la compra en uno: desaparece en los dos.

## 3 · Lo que espera a Dan (no es tanda todavía)

- Apple Pay y banco sin doble aviso (YAL-406) y la tarjeta que pasa a «El banco lo confirmó» por push (YAL-408): el
  servidor de esas piezas no está desplegado (la ruta nueva responde 404 en staging y producción). Sus guiones están en
  sus tickets de done; se corren después del despliegue.

## Lo que pasó a done en este barrido

| Item | Motivo | Evidencia |
|---|---|---|
| `YAL-391` Cuotas en la tarjeta: el corte cuadra con el banco | Flujo cubierto por pruebas (caso 4) | `CorteCuadraConElBancoTests`, `TarjetaTresPartesTests` y 354 unitarias de lo nuevo en verde; `Cuotas24UITests` 4/4 |
| `YAL-405` Tarjeta de Apple Pay con cuenta y categoría, y que se vaya | Una tarjeta mal rellenada no pierde datos: no pasa el filtro doble | `LiveActivities24CuentaYCierreTests` en verde, `LiveActivities24UITests` 4/4, `capturas/la-applepay-sin-app-es-oscuro.jpg` |

## Lo que se queda

| Card o ticket | Qué es | Qué lo retiene |
|---|---|---|
| `YAL-420` Textos «Aprobar en Yala» y monto de la isla | Identidad de la Live Activity, pieza 1 | Su PR no ha entrado en 2.4 (rojo del gateway, `YAL-427`); la isla, en el humo del punto 1 |
| `YAL-421` Tarjeta índigo con el logo | Identidad de la Live Activity, pieza 2 | Igual que la anterior |
| `YAL-406` Apple Pay y banco sin doble aviso | Servidor | Despliegue de Dan y un pago real |
| `YAL-408` La tarjeta se actualiza y se retira por push | Servidor | Despliegue de Dan y un pago real |
| `YAL-43` Primeros pasos guardado en la cuenta | Decisión | Jürgen decide si se hace la capa S1 (como en la build 1) |
| `YAL-37` Yala web: entrar en producción | Web | Cuentas de Jürgen en producción; no es prueba de la app |
| `2026-12-10-cuotas-2-4-device-qa` | Cuotas en el iPhone (ticket) | Su flujo lo cubren las pruebas de interfaz de cuotas (verdes); mover el ticket queda fuera del `toca:` de esta sesión |
| `2026-12-09-ventas-en-cuotas-2-4` | Ventas en cuotas (ticket) | El ×100 de la build 1 está arreglado y fijado (prueba nueva de este barrido); la venta entre dos teléfonos sigue en su guion; mover el ticket queda fuera del `toca:` |
| `groups-settlement-reminder-stale-clock` | Reloj del recordatorio de deuda (ticket) | Sin cambios desde la build 1; fuera del alcance de este barrido |
| `2026-11-21-ia-ampliada-produccion-navegadores-publicada` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance |
| `2026-11-22-cuenta-limite-tarjeta-campo-sincronizado` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance |
| `2026-12-02-fluidez-panel-y-scroll` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance |
| `2026-12-03-legal-y-privacidad-2-3-1` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance |
| `2026-12-03-solo-gastos-lote-d-fuera-de-pantalla` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance |
| `2026-12-04-tirones-registros-y-panel-2-3-1` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance |
| `cloud-activation-time-is-unmeasured-between-the-claim-and-the-cutover` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance |
| `insights-small-recurring-spending-card` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance |
| `new-record-suggests-previous-descriptions` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance |
| `onboarding-sigue-los-estilos-del-resto-de-la-app` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance |
| `own-telemetry-panel-by-sections` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance |
| `scheduled-payments-show-subscription-logos` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance |
| `siri-free-users-on-device-model-awaits-decision` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance |
