---
id: 2026-12-18-cuotas-adelanto-parcial-ios
status: done
priority: medium
area: cuotas
created: 2026-12-18
updated: 2026-12-18
card: YAL-598
source: encargo 2026-12-18-cuotas-adelanto-parcial-ios (parte 1 de 2; la web es YAL-606). Autorizado por Jürgen el 18-dic, decisión t2471u.
---

# Cuotas iOS: adelantar cuotas (pago parcial anticipado) y migración SQL

## Qué cambia para quien usa Yala

- En el detalle de una compra en cuotas con tarjeta aparece **«Adelantar cuotas»**, junto a «Quitar las cuotas», mientras
  queden cuotas por adelantar.
- La hoja pregunta **cuántas** adelantar (de 1 a las que quedan) y enseña, antes de confirmar: cuánto pagas ahora, el
  interés que te ahorras (si la compra tiene interés), cuántas cuotas quedan y la fecha de la nueva última cuota.
- Adelantar paga ya las **últimas** cuotas: el plan termina antes y la cuota de cada mes no cambia. Lo adelantado pasa a
  lo facturado de la tarjeta; lo que debes en total no cambia.
- En el calendario, las cuotas adelantadas salen como **«Adelantada»**, y arriba aparece «Ya adelantaste S/ X».
- El interés de las cuotas adelantadas deja de cobrarse en los apuntes de interés de la tarjeta.
- Se puede adelantar varias veces: se acumula. «Quitar las cuotas» quita también el adelanto.
- Sincroniza por iCloud y por Modo Nube: el otro teléfono ve el mismo calendario. Un teléfono con una versión vieja de
  la app no pisa el adelanto.

## Qué se tocó

- Modelo: `TransactionItem.installmentPrepaidCount` (`Int?`, migración ligera).
- Cálculo: `CompraEnCuotasLogic` (términos con adelanto, cuotas pendientes, simulación del adelanto al céntimo, estado
  y calendario), `CompraEnCuotasService` (adelantar, deshacer y quitar), `CuotasTarjetaLogic` (fin del plan).
- Pantalla: `CompraEnCuotasDetailView` (botón, hoja `AdelantarCuotasSheet`, estado «Adelantada», fila «Ya adelantaste»),
  `L10n+Cuotas24` y 13 textos nuevos en los 16 `Cuotas24.strings`.
- Sync: columna `tx_items.installment_prepaid_count` con `since` 19 (`capability_manifest.json` v19,
  `SyncCapability.cuotasAdelantoSince`), emisión, aplicación, apunte para teléfonos v18 y reemisión al subir a v19.
- SQL (no aplicado): `webapp/supabase/web8_02_cuotas_adelanto.sql` (columna, función `web_adelantar_cuotas` y
  verificación) y `web8_02_rollback.sql`.
- Fuera del `toca:` del encargo (necesario para que cuadre): `CreditCardReminderScheduler` (el aviso de la tarjeta usa
  el adelanto), `InteresCuotasLogic` (sin interés en las adelantadas), `CloudSyncEngine` y `AccountLinkReemit` (apunte
  y reemisión), los dos `.ckdb` de desarrollo (`CD_installmentPrepaidCount`), `supabase-staging.ddl`,
  `gateway/test/manifest.capability.test.ts` y `config.test.ts` (v19), `AccountLineSyncTests`,
  `PersonalCloudKitSchemaParityTests` (campo pendiente de Production), `InteresCuotasServiceTests` (cuenta 6 escrituras,
  no 4) y el XCUITest nuevo `YalaUITests/Cuotas24/AdelantoParcial/`.

## Pruebas

- Nuevas: `YalaTests/Cuotas24/AdelantoParcial/` (lógica, servicio y sync; 27 casos) y
  `YalaUITests/Cuotas24/AdelantoParcial/AdelantoParcialUITests` (adelanta 2 cuotas de punta a punta).
- Mutantes: sin sumar el capital adelantado a lo facturado, o cobrando interés a las adelantadas, caen los casos de
  intereses y de estado de cuenta; borrar el apunte antes de reemitir en la subida a v19 tumba
  `subirAv19_conLosRelojesIlegibles_noPierdeElApunte`.
- Suite completa de `YalaTests`: 19.638 verdes. Los 3 rojos de `VolverAProSandboxTests` pasan aislados y ya están en
  `tickets/backlog/2026-12-16-barrido-qa-2-4-build-5-hallazgos.md`.

## Para Dan: despliegue (nada aplicado ni desplegado)

1. `web8_02_cuotas_adelanto.sql` en **staging**: exige web6_01 y el rol `yala_web`. Su bloque `DO $$` aborta si algo no
   cuadra. Luego en producción.
2. El Worker del gateway con `manifest_version: 19`, staging y luego producción. **Nunca antes del paso 1**: un Worker
   v19 sin la columna da 502 en el Merkle de los teléfonos v19.
3. CloudKit: desplegar el campo `CD_installmentPrepaidCount` (`CD_TransactionItem`) a **Production** antes del build de
   TestFlight que lo escribe. `scripts/asc-preflight.sh` frena la subida mientras siga en `pendingProductionDeploy` de
   `PersonalCloudKitSchemaParityTests`; tras desplegarlo, quitarlo de esa lista.
4. Marcha atrás: Worker a v18 primero, luego `web8_02_rollback.sql` (deja la columna si alguna fila ya tiene adelanto).

## Queda para la web (YAL-606)

- Quitar las cuotas desde la web tiene que mandar también `installment_prepaid_count: null`.
- `web_upsert_tx_item` (el genérico) acepta la columna pero no valida su rango: la web escribe el adelanto por
  `web_adelantar_cuotas`, que sí lo valida.
