# Tanda para Jürgen · 2.4 build 3 (barrido del 15-dic-2026)

<!-- guion-check:inicio -->
> ✅ **Nada fuera:** los 16 de `tickets/qa/` y las cards «in qa» del tablero salen en el guion · comprobado el 2026-12-15 con `qa/scripts/guion-tanda-check.py`.
<!-- guion-check:fin -->

Lo que el simulador y las pruebas no cierran. Nada de esto frena la subida. Unos 20 minutos en total.

## 1 · Vaciar y volver a iCloud entre dos teléfonos (Yala Dev, staging) — 12 min

Por qué se queda: sincronización entre dos aparatos (grave si falla), y el barrido no tiene la contraseña de
`test@yala-app.pe`, así que no pudo montar dos sesiones. La lógica está cubierta por las pruebas de
`YalaTests/VaciarDatosSinRestos/` y `YalaTests/VolverAICloudSinRestos/`, todas en verde. Hacen falta dos aparatos con
Yala Dev y `test@yala-app.pe`, con sus datos en la cuenta de Yala.

1. En el primero, crea un gasto `PRUEBA-uno` en una cuenta con categoría y etiqueta. Espera a verlo en el segundo.
2. Pon el segundo en modo avión y apunta ahí `PRUEBA-dos` en esa misma cuenta.
3. En el primero: Ajustes › «Vaciar datos», hasta el final.
4. Quita el modo avión del segundo y ábrelo. `PRUEBA-uno` desaparece; `PRUEBA-dos` sigue, con su cuenta, su categoría y
   su etiqueta.
5. En el segundo: Ajustes › «Dónde viven tus datos» › «Volver a tu iCloud» y, mientras espera, «Cancelar y seguir en tu
   cuenta de Yala». En el primero no aparece ningún movimiento repetido ni de otra época.

## 2 · Humo con la build 3 de TestFlight en el iPhone 14 — 5 min

Por qué se queda: un pago real de Apple Pay no se monta en el simulador, y el iPhone 14 trae la build 2, sin nada de esto.

1. Con Yala cerrada, paga algo pequeño con Apple Pay. La tarjeta de la pantalla bloqueada lleva a Yala IA al lado del
   logo, y los botones salen enteros al mantener pulsada la isla.
2. Abre la Bandeja: el chip «Avisos» está junto a «Pendientes», y el pago sale una sola vez.
3. Ajustes › Integraciones › Apple Pay: enciende la pausa y paga otra vez. No llega ningún aviso «por revisar».

## 3 · Una decisión

- **¿Cómo se llama la mascota fuera del español?** Hoy es «Yala IA» en los 16 idiomas, y el resto de la app dice «Yala
  AI» en inglés, japonés, neerlandés y polaco, y «Yala KI» en alemán. Card
  [YAL-470](https://linear.app/yala-pe/issue/YAL-470/la-mascota-se-llama-yala-ia-en-ingles-aleman-y-japones-y-la-app-dice).

## Lo que se queda en QA

| Card o ticket | Qué es | Qué lo retiene |
|---|---|---|
| `YAL-43` Primeros pasos guardado en la cuenta | Decisión | Jürgen decide si se guarda en la cuenta (igual que en la build 2) |
| `YAL-37` Yala web: entrar en producción | Web | Cuentas de Jürgen en producción; no es prueba de la app |
| `2026-12-10-cuotas-2-4-device-qa` | Cuotas en el iPhone | Sin cambios desde la build 2 |
| `2026-12-09-ventas-en-cuotas-2-4` | Ventas en cuotas | La venta entre dos teléfonos sigue en su guion |
| `groups-settlement-reminder-stale-clock` | Reloj del recordatorio de deuda | Sin cambios desde la build 2 |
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
