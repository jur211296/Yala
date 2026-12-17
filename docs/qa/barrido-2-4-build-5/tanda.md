# Tanda para Jürgen · 2.4 build 5 (barrido del 17-dic-2026)

<!-- guion-check:inicio -->
> ✅ **Nada fuera:** los 16 de `tickets/qa/` y las cards «in qa» del tablero salen en el guion · comprobado el 2026-12-17 con `qa/scripts/guion-tanda-check.py`.
<!-- guion-check:fin -->

Lo que el simulador y las pruebas no cierran. Nada de esto frena la subida. Unos 20 minutos en total.

## 1 · Volver a iCloud con otro dispositivo escribiendo (Yala Dev, staging) — 10 min

Por qué se queda: si falla, se pierden registros de iCloud, y el simulador no tiene iCloud real. La lógica está cubierta
por `VueltaCuentaMigradaTests`. Hacen falta dos aparatos con Yala Dev y el mismo Apple ID, con una cuenta migrada.

1. En el segundo aparato, sin pasarlo a la cuenta de Yala, crea un gasto `PRUEBA-otro`.
2. En el primero: Ajustes › «Dónde viven tus datos» › «Volver a tu iCloud». Debe preguntar por lo del otro dispositivo.
3. Elige «Ahora no». No empieza nada y `PRUEBA-otro` sigue en el segundo.
4. Repite y elige «Sumarlos». Al terminar, `PRUEBA-otro` está en los dos, una sola vez.

## 2 · Humo con la build 5 de TestFlight en el iPhone 14 — 8 min

Por qué se queda: un aviso real del banco y un pago de Apple Pay no se montan en el simulador.

1. Toca la notificación de un movimiento del banco. Se abre la Bandeja con esa fila marcada con un borde, sin abrir el
   registro.
2. Abre un borrador que sea un traspaso tuyo, toca «Editar gasto» arriba y elige «Transferencia». Elige la otra cuenta
   y guarda: los dos saldos se mueven y no cuenta como gasto.
3. Ajustes › Personalización › «Yala IA»: apaga «Mostrar a Yala IA». Los íconos de ayuda vuelven al círculo de siempre.
   Enciéndela otra vez.

## 3 · Vaciar y volver a iCloud entre dos teléfonos

El mismo guion de la build 3 (`docs/qa/barrido-2-4-build-3/tanda.md`, punto 1) sigue sin hacerse.

## Lo que se queda en QA

| Card o ticket | Qué es | Qué lo retiene |
|---|---|---|
| `YAL-56` Apple Pay en pausa | El iPhone sigue avisando «por revisar» | Un pago real de Apple Pay |
| `YAL-43` Primeros pasos guardado en la cuenta | Decisión | Jürgen decide si se guarda en la cuenta |
| `YAL-37` Yala web: entrar en producción | Web | Cuentas de Jürgen en producción; no es prueba de la app |
| `2026-12-10-cuotas-2-4-device-qa` | Cuotas en el iPhone | Sin cambios desde la build 4 |
| `2026-12-09-ventas-en-cuotas-2-4` | Ventas en cuotas | La venta entre dos teléfonos sigue en su guion |
| `groups-settlement-reminder-stale-clock` | Reloj del recordatorio de deuda | Sin cambios desde la build 4 |
| Los demás de `tickets/qa/` | Tickets de 2.3 o 2.3.1 | No son de 2.4: fuera del alcance, como en la build 3 |
