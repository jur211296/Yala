Yala
# Cuotas iOS: adelantar N cuotas (pago parcial anticipado) + migración SQL
---
toca: Yala/Models/TransactionItem.swift, Yala/App/Logic/Cuotas24/CompraEnCuotasLogic.swift, Yala/App/Logic/Cuotas24/CompraEnCuotasService.swift, Yala/App/Logic/Cuotas24/CuotasTarjetaLogic.swift, Yala/App/Logic/CreditCardStatementLogic.swift, Yala/App/Views/Planning/Cuotas24/CompraEnCuotasDetailView.swift, Yala/Utils/L10n+Cuotas24.swift, Yala/Services/CloudSync/DeltaEmitter.swift, Yala/Services/CloudSync/EntityEmissionMap.swift, Yala/Services/CloudSync/EntityApplyMap.swift, Yala/Services/CloudSync/SyncCapability.swift, capability_manifest.json, webapp/supabase/web8_02_cuotas_adelanto.sql, webapp/supabase/web8_02_rollback.sql, YalaTests/Cuotas24/AdelantoParcial/
cierre: cierra-sola
esfuerzo: high
card: YAL-598
escrito: 2026-12-18
pruebas-ui: no
---

Fecha: 2026-12-18

Escrito: 2026-12-18 16:40 Lima, en el chat de Frank. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 1 de 2 — Adelantar cuotas con pago parcial anticipado en 2.4 (iOS primero, luego web en YAL-606). Autorizado por Jürgen el 18-dic en el chat de Frank (decisión `t2471u`, recibo `01MA5HE1P7B5935ARZQMJPDP22`).

Card en Linear (Media, v2.4): **YAL-598** — Cuotas iOS: adelantar cuotas (pago parcial anticipado) + migración SQL. https://linear.app/yala-pe/issue/YAL-598/cuotas-ios-adelantar-cuotas-pago-parcial-anticipado-migracion-sql

## Contexto
Hoy una compra en cuotas en tarjeta de crédito solo permite «Quitar las cuotas» (que devuelve la compra entera al gasto normal de la tarjeta). En la vida real es común adelantar 1 o varias cuotas (pago parcial anticipado) sin cancelar todo el plan, o liquidar las cuotas pendientes sin perder el historial de que fue una compra en cuotas.

## Qué se pide
1. **Modelo y SwiftData (`TransactionItem.swift`):**
   - Agregar campo opcional/retrocompatible (p. ej. `installmentPrepaidCount: Int?` o nombre coherente con `installmentCount` / `installmentAnnualRate` / `installmentFirstDueDate`) que guarde cuántas cuotas se adelantaron/pagaron anticipadamente (rango válido `0...(installmentCount - 1)` para parcial, o `installmentCount` si se liquidaron todas; `nil` o `0` = sin adelanto).
   - Sin romper migración ligera de SwiftData (valor por defecto `nil`).
2. **Lógica pura y estado de tarjeta (`CompraEnCuotasLogic.swift`, `CuotasTarjetaLogic.swift`, `CreditCardStatementLogic.swift`, `CompraEnCuotasService.swift`):**
   - Incorporar `cuotasAdelantadas` en `CompraEnCuotasLogic.Terminos` (con default `0` para no romper llamadores) y calcular con precisión al céntimo:
     - Cuántas cuotas quedan pendientes (descontando las ya vencidas/facturadas y las adelantadas).
     - El monto total adelantado y lo que aún falta por facturar en ciclos futuros (`upcomingInstallments` y uso de línea de tarjeta, asegurando que la línea y los totales de tarjeta queden consistentes).
     - Servicio `CompraEnCuotasService` con acción atómica para registrar/ajustar adelanto de `N` cuotas (validando límites: `1...pendientes`).
3. **UI en iOS (`CompraEnCuotasDetailView.swift`, `L10n+Cuotas24.swift`, 16 `Cuotas24.strings`):**
   - **MOBBIN EN DISEÑO (regla dura):** antes de diseñar o tocar la hoja/flujo de adelantar cuotas, busca referencias en Mobbin de flujos de pago anticipado / adelanto de cuotas en apps fintech (selector de cuántas cuotas adelantar, resumen del monto y de las cuotas restantes, confirmación clara). Documenta las referencias usadas en el cierre.
   - En `CompraEnCuotasDetailView`, agregar acción «Adelantar cuotas» (junto a «Quitar las cuotas», visible cuando quedan cuotas pendientes) que abre una hoja limpia para elegir cuántas cuotas adelantar (`1...pendientes`), ver el monto estimado y cómo cambia el calendario/pendientes, y confirmar.
   - Marcar visualmente en el calendario las cuotas adelantadas con su etiqueta clara en los 16 idiomas (`Cuotas24.strings`).
4. **Sincronización y SQL (`DeltaEmitter`, `EntityEmissionMap`, `EntityApplyMap`, `SyncCapability`, `capability_manifest.json`, `webapp/supabase/web8_02_cuotas_adelanto.sql` + `web8_02_rollback.sql`):**
   - Sincronizar el nuevo campo en `tx_items` (columna `installment_prepaid_count integer`) siguiendo el patrón exacto de `installment_count`, actualizando `capability_manifest.json` si corresponde.
   - Escribir `webapp/supabase/web8_02_cuotas_adelanto.sql` (idempotente: `ALTER TABLE public.tx_items ADD COLUMN IF NOT EXISTS installment_prepaid_count integer`, check constraint válido, actualización de RPCs cerradas de escritura/lectura de cuotas para aceptar y devolver `installment_prepaid_count`, incluyendo la RPC de adelanto para que la Parte 2 web la consuma directo, con bloque de verificación `DO $$ ... $$`) y `webapp/supabase/web8_02_rollback.sql`.
   - **No aplicar el SQL.** Dejar nota clara para Dan en el cierre con los pasos exactos de aplicación en Supabase.
5. **Pruebas:**
   - Pruebas unitarias en `YalaTests/Cuotas24/AdelantoParcial/` cubriendo: adelanto parcial (1 y N cuotas), liquidación total, impacto en `CreditCardStatementLogic` (uso de línea y `upcomingInstallments`), validación de límites, emisión/aplicación de delta y paridad de las nuevas claves en los 16 idiomas.

## Qué NO hay que tocar
- (Los 16 archivos `Yala/Resources/*.lproj/Cuotas24.strings` y `tickets/done/...` no se listan uno por uno en `toca:` para mantenerlo <= 15 rutas; sí se pueden editar, anotándolo en el cierre.)
- No tocar `webapp/src/` ni `webapp/test/` (eso va en la sesión hija encadenada `cuotas-adelanto-parcial-web`, YAL-606).
- No tocar préstamos bancarios ni el flujo de saldo inicial en cuotas fuera del cálculo compartido.
- No aplicar SQL ni desplegar a Supabase/Cloudflare.

## Cómo se sabe que está bien
- En iOS se puede adelantar 1..pendientes cuotas desde el detalle de una compra en cuotas, el calendario y la línea de la tarjeta cuadran al céntimo, y los deltas sincronizan el campo nuevo.
- `web8_02_cuotas_adelanto.sql` y su rollback son idempotentes y dejan lista la columna y RPC para la Parte 2 web.
- Compilación y pruebas unitarias nuevas en verde.

## Pruebas y dispositivos
- Pipeline serial de Yala: limpiar (simuladores muertos, DerivedData de sesiones cerradas, cachés de XcodeBuildMCP de worktrees que ya no existen) → compilar UNA vez con `xcodebuild build-for-testing -jobs 2` (simulador por su id, `-derivedDataPath` propio) sin simulador encendido → encender 1 simulador → correr pruebas filtradas con `test-without-building -only-testing:…` → apagarlo. No solapes compilación, simulador y tests. La suite completa, una sola vez antes del PR.
- Permiso explícito para usar un segundo simulador (tope: 2 simuladores en la Max, 1 en la Mini) o el iPhone 14 de QA por DeviceMCP. Si el iPhone 14 está ocupado (`python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador sin reintentar en bucle. Reglas obligatorias del iPhone 14 de QA:
  - Solo `Debug-Dev` y cuenta `test@yala-app.pe`. Nunca instales un build Debug encima del Yala de TestFlight.
  - No toques datos reales ni modifiques los existentes. Todo registro de prueba debe llamarse `PRUEBA-…` y borrarse antes de cerrar (lista de lo creado y borrado en el cierre).
  - Nada en Compartido ni en grupos reales. No cierres sesión, no fuerces restaurar, no desinstales, reinstales ni actualices TestFlight.
  - Nunca uses el iPhone 18 Pro Max personal de Jürgen.
- Al arrancar y al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.

## Reglas de la sesión
- Rama base: `2.4`. Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- PR contra `2.4` en auto-merge apenas quede abierto; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR: `Closes YAL-598`.
- Commits y PR sin firma de IA.
- No despliegues nada a Cloudflare/Supabase ni ejecutes envíos reales o SQL en vivo. Deja la nota para Dan con los pasos de `web8_02_cuotas_adelanto.sql`.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero (API de pago, créditos, servicios con cobro) no se corre.
- No toques los `.ckdb` sin commitear de `~/Yala`.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección». Al haber cambio visible en iOS, deja capturas antes y después en `capturas/`, listadas en el cierre.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros.
- Termina con `/cerrar-total`.


## Paso 0 — decisiones (resueltas en autónomo, modo semi; discutibles en el PR)

1. **Qué cuotas se adelantan.** Las ÚLTIMAS N (prepago con reducción del plazo, como lo aplican los bancos peruanos por
   defecto). El plan termina N meses antes; la cuota mensual no cambia. Alternativa descartada: bajar la cuota (reparto
   del capital entre las que quedan): rehace el plan francés y no cabe en un entero.
2. **El campo es acumulado** (`installmentPrepaidCount`, 0…`installmentCount`). Liquidar = adelantar todas las pendientes.
   «Deshacer adelanto» lo pone a `nil`.
3. **Lo adelantado cuenta como facturado desde ya**: en el estado de cuenta `debtToday` no cambia, sube lo facturado y
   baja lo que queda en cuotas. `CreditCardStatementLogic` no necesita cambio de cálculo.
4. **Qué se puede adelantar**: las cuotas posteriores a la del pago abierto (`pagoAbierto ?? hoy`); la cuota ya facturada
   se paga en su pago normal.
5. **Interés**: el de las cuotas adelantadas se ahorra; el apunte de interés automático salta esas filas
   (`InteresCuotasLogic`, fuera del `toca:` por una línea; anotado).
6. **SQL sin CHECK en la tabla**, contra la letra del encargo («check constraint válido»): la convención medida del repo
   (cuotas_2_4, g41_01) es columna nullable sin CHECK, porque un CHECK rechaza la fila ENTERA de un teléfono. El rango
   lo valida `web_adelantar_cuotas` y el iPhone lo acota al leer.
7. **RPC de la web** `web_adelantar_cuotas(p_sync_id, p_prepaid_count, p_row_hlc)` con el TOTAL acumulado (idempotente);
   la lectura y `web_upsert_tx_item` genéricos ya aceptan y devuelven la columna sin tocarlos.
8. **Sync v19** (`cuotasAdelantoSince`), supresión de una columna con el molde de `meta_ref`. Fuera del `toca:`,
   imprescindibles para que el canal no se rompa: `CloudSyncEngine`, `AccountLinkReemit`, los dos `.ckdb` de desarrollo,
   `PersonalCloudKitSchemaParityTests`, `AccountLineSyncTests` y dos tests del gateway que fijan la versión.
9. **Mobbin sin sesión** en Chrome: sin referencias reales; patrón de hoja con stepper, monto y resumen del cambio.
10. **UI**: botón «Adelantar cuotas» junto a «Quitar las cuotas», solo con pendientes > 0 y si no es parte del saldo
    inicial; hoja con selector 1…pendientes, lo que pagas ahora, interés ahorrado, cuotas que quedan y nueva última cuota.
