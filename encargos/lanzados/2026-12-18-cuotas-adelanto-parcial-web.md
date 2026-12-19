Yala
# Cuotas web: adelantar N cuotas (pago parcial anticipado)
---
toca: webapp/src/worker/lecturas/cuotasCalculo.ts, webapp/src/worker/lecturas/cuotas.ts, webapp/src/worker/escrituraCuotas.ts, webapp/src/worker/rutasEscritura.ts, webapp/src/client/app/api.ts, webapp/src/client/app/Cuotas.tsx, webapp/src/client/app/cuotas.css, webapp/src/client/i18n/areas/cuotas.ts, webapp/test/cuotas.test.ts, webapp/test/paridad/cuotas-escritura.test.ts, tickets/done/2026-12-18-cuotas-adelanto-parcial-web.md
depende: Yala/cuotas-adelanto-parcial-ios
cierre: cierra-sola
esfuerzo: high
card: YAL-606
escrito: 2026-12-18
pruebas-ui: no
---

Fecha: 2026-12-18

Escrito: 2026-12-18 16:40 Lima, en el chat de Frank. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 2 de 2 — Llevar el adelanto parcial de cuotas a Yala web en 2.4, encadenada detrás de `Yala/cuotas-adelanto-parcial-ios` (YAL-598). Autorizado por Jürgen el 18-dic en el chat de Frank (decisión `t2471u`, recibo `01MA5HE1P7B5935ARZQMJPDP22`).

Card en Linear (Media, v2.4): **YAL-606** — Cuotas web: adelantar cuotas (pago parcial anticipado). https://linear.app/yala-pe/issue/YAL-606/cuotas-web-adelantar-cuotas-pago-parcial-anticipado

## Contexto
La Parte 1 (`cuotas-adelanto-parcial-ios`, YAL-598) agregó `installment_prepaid_count` en iOS, la lógica de cálculo de cuotas adelantadas y la migración `webapp/supabase/web8_02_cuotas_adelanto.sql` con la columna y RPC cerrada para adelantar cuotas. Falta llevar esa misma experiencia y paridad exacta de cálculo a `webapp/`.

## Qué se pide
1. **Lectura y cálculo en Worker (`cuotasCalculo.ts`, `cuotas.ts`):**
   - Leer `installment_prepaid_count` desde `tx_items` y replicar con paridad exacta al céntimo el cálculo de iOS (cuotas pagadas, adelantadas, pendientes, próximo cobro, monto adelantado y saldo futuro).
   - Mantener compatibilidad si la columna viene `null` o `0`.
2. **Escritura en Worker (`escrituraCuotas.ts`, `rutasEscritura.ts`, `api.ts`):**
   - Exponer la ruta de escritura para adelantar `N` cuotas llamando a la RPC cerrada creada en `web8_02_cuotas_adelanto.sql`, validando rango (`1...pendientes`), sesión web y bandera de escritura.
3. **UI en Web (`Cuotas.tsx`, `cuotas.css`, `webapp/src/client/i18n/areas/cuotas.ts`):**
   - **MOBBIN EN DISEÑO (regla dura):** consulta referencias en Mobbin y alinea el flujo web con la hoja de iOS de Parte 1 (selector claro de 1..pendientes cuotas, vista previa del monto adelantado y cuotas restantes, confirmación explícita y estado visual de cuotas adelantadas en el calendario). Documenta las referencias usadas en el cierre.
   - Textos completos en los idiomas soportados por `webapp/src/client/i18n/areas/cuotas.ts`.
4. **Pruebas (`webapp/test/cuotas.test.ts`, `webapp/test/paridad/cuotas-escritura.test.ts`):**
   - Cubrir cálculo con adelanto parcial y total (paridad con iOS), validación de errores de entrada, llamada a la RPC y render/flujo de adelantar cuotas.

## Qué NO hay que tocar
- No tocar `Yala/`, `YalaTests/` ni código Swift/iOS.
- No aplicar SQL ni desplegar a Cloudflare/Supabase (dejar nota clara para Dan en el cierre indicando que requiere `web8_02_cuotas_adelanto.sql` aplicada antes del despliegue web).

## Cómo se sabe que está bien
- En la web se puede adelantar 1..pendientes cuotas desde el detalle de una compra en cuotas, el calendario y los totales cuadran al céntimo con iOS.
- `npm test` y typecheck/build de `webapp/` en verde.

## Reglas de la sesión
- Rama base: `2.4`. Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- PR contra `2.4` en auto-merge apenas quede abierto; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR: `Closes YAL-606`.
- Commits y PR sin firma de IA.
- No despliegues nada a Cloudflare/Supabase ni ejecutes envíos reales o SQL en vivo. Deja la nota para Dan.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero no se corre.
- No toques los `.ckdb` sin commitear de `~/Yala`.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección». Si hay cambio visible en web, deja capturas antes y después en `capturas/`, listadas en el cierre.
- Termina con `/cerrar-total`.


## Paso 0 — decisiones (resueltas en autónomo, modo semi; nadie contesta)

1. **¿Sobre qué base, si la parte 1 (PR de iOS) no ha entrado?** Sobre su rama: la web necesita su manifiesto
   (`installment_prepaid_count`, v19) para «Quitar» con adelanto. El PR va contra `2.4` y entra detrás del de iOS.
2. **¿Dónde se calcula la vista previa?** En el servidor (`cuotasCalculo.ts`), una opción por número de cuotas en la
   lectura: un solo port de la lógica de iOS, y la página no repite cuentas.
3. **¿Desde qué fecha se cuentan las que se pueden adelantar?** El pago abierto de la tarjeta (o hoy sin días), como
   `CompraEnCuotasService.referenciaDeAdelanto`. El servidor vuelve a validar al escribir.
4. **¿Qué se manda a la RPC?** El TOTAL acumulado (`web_adelantar_cuotas` es idempotente por número).
5. **¿Y si la nube aún no tiene la columna?** Las lecturas releen sin ella y todo sale como antes; «Adelantar» contesta
   409 `escritura_apagada`.
6. **¿Cuentas, detalle del registro y conciliador?** Fuera: card aparte (YAL-615). Sí entra `tarjeta.ts`
   (`porFacturar` con `capitalFacturado`), una línea, para que la función no quede mal con adelantos.
7. **Selector de cuántas:** − / número / + (el Stepper del iPhone). Mobbin sin sesión: referencia, la hoja de iOS.
8. **Textos:** los 13 del iPhone en 16 idiomas + 5 propios de la web, traducidos en la sesión.
