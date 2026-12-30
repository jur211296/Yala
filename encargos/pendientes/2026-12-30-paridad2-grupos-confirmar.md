Yala
# Grupos en la web: confirmar pagos y dejarlo en tu cuenta (continuación 2 de 2)
---
card: YAL-903
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad2-grupos-repartir
toca: webapp/src/client/app/Grupos.tsx, webapp/src/client/app/GrupoGestion.tsx, webapp/src/client/app/GastoGrupo.tsx, webapp/src/client/app/api.ts, webapp/src/client/i18n/areas/grupos-pagos.ts, webapp/src/worker/app.ts, webapp/src/worker/groupsWrite.ts, webapp/src/worker/groups.ts, webapp/src/worker/escrituraBandejaGrupos.ts, webapp/src/worker/escrituraGrupos.ts, webapp/src/worker/escrituraPersonal.ts, webapp/src/worker/rutasEscritura.ts, webapp/test/paridad2-grupos/, tickets/backlog/2026-12-29-paridad-grupos-confirmar-pagos-1.md, tickets/done/2026-12-29-paridad-grupos-confirmar-pagos-1.md, tickets/backlog/2026-12-29-paridad-grupos-confirmar-pagos-2.md, tickets/done/2026-12-29-paridad-grupos-confirmar-pagos-2.md
---

## Contexto

Escrito el 2026-12-30 por la sesión `paridad2-grupos`, que se cortó por compactaciones (ADR-152 de casa). Dejó hecha y probada la parte del servidor de YAL-853. Este encargo lleva a Yala web la confirmación de pagos y lo que apuntas en un grupo a tus cuentas. Va después de la continuación 1 (repartos), porque toca los mismos ficheros.

## Lo que ya está hecho (PR de YAL-853, en `2.4`)

Léelo en este orden: `encargos/lanzados/2026-12-29-paridad2-grupos.md`, sección «Paso 0» (D1–D11, ya decididas: no se reabren), y luego:

- **`shared-core/src/logic/groupSplitModes.ts`**: los cuatro repartos con las reglas del iPhone. `repartir`, `loQueFalta`, `pistaDe`, `importesDe`, `quienesParticipan`, `cambiarDeModo`, `valoresGuardados`, `numeroEscrito`. Las claves van en el orden de la app (`enOrden`). Probado en `webapp/test/paridad2-grupos/repartos.test.ts`.
- **`gateway/src/web/groupsWriter.ts`**: `addWebExpense` y `editWebExpense` aceptan `parts` + `split` (`exact` · `percentage` · `shares`) y `category` (al editar, `null` la quita); cualquiera de las 54 monedas; `confirmWebSettlement`, expuesta en `gateway/src/worker.ts` como `confirmSettlement(token, {groupId, id})`. Al editar sin tocar el reparto, manda las partes guardadas sin `split`: así su tipo no cambia. Rechazos nuevos: `invalid`/`category`, `not_allowed`/`receiver`.
- **`webapp/supabase/web9_13_paridad_grupos.sql`** con su marcha atrás y su prueba (`bash webapp/test/paridad2-grupos/sql/correr.sh`): editar con cuatro repartos y categoría, `web_confirm_group_settlement`, `web_group_expense_account`, `web_group_settlement_account`. **No está aplicado en ningún entorno**: lo aplica Dan. La web no puede romperse sin él (D9).

Nada de esto se ve todavía: el Worker de la web y las pantallas no lo usan.

## Qué se pide

Resolver enteros `tickets/backlog/2026-12-29-paridad-grupos-confirmar-pagos-1.md` y `…-confirmar-pagos-2.md`:

1. **GRU-06** · «Sí, lo recibí» y «No me llegó» en el aviso de pago pendiente. «Sí» solo le sale a quien recibe y llama a `confirmSettlement` (ruta nueva en `GESTION_DE_GRUPOS` de `app.ts`, con `parseRowRef`); si el pago ya no cabe en la deuda, pregunta antes (`groups.saldar23.confirmOver.*`). «No me llegó» borra el pago, previa pregunta, por la ruta de borrar que ya existe (D7).
2. **GRU-08** · Pedir la cuenta al apuntar un gasto o un pago que hiciste tú, filtrada por moneda y sin hacerla obligatoria (D5). Primero se escribe en el grupo y después tu registro (D4), con `web_group_expense_account` o `web_group_settlement_account`. Si el segundo paso no se puede o no elegiste cuenta, el aviso dice que falta completarlo.
   - Molde del gasto: `llevarAGrupo` y sus piezas en `escrituraBandejaGrupos.ts` (`registroDe`, `elPrestamo`, `misCuentas`; hoy son privadas). Molde del pago: `registrarPago`.
   - Añade las dos funciones a la lista cerrada de `escrituraPersonal.ts` (`WEB_RPCS_*` y `WEB_RPCS_TODAS`) y una línea por ruta en `rutasEscritura.ts`.
   - El pago lleva la subcategoría de sistema «Liquidación enviada» (`subcategory.system.settlementSent`), que está en el idioma de la persona: hace falta una lista como `LOAN_TO_GROUPS_NAMES` de `shared-core/src/logic/groups.ts`, con una prueba que la compare con los `.lproj`.
   - La web no escribe la pata virtual del pago en «Grupos»: la crea el iPhone (D10).
   - Desde la Bandeja, `ExpenseSheet` no pide cuenta: eso ya lo hace `quitarElPendiente` en `BandejaCompartir.tsx`.
3. **GRU-35** · Un pago sin confirmar dice quién lo apuntó y quién falta que confirme, y hay un aviso junto a la deuda. `pagoDe` (`groups.ts`) tiene que devolver las claves de quien paga y recibe y quién lo registró (`recorded_by_member_key`, resuelto con `memberRefResolver`).
4. **GRU-59** · Bloque «En tus finanzas» en el detalle del gasto, con el importe, la cuenta y el enlace al registro; solo si lo hay. `patasDelGasto` ya lee `tx_items` por `split_expense_id`: no hace falta SQL.
5. **GRU-61** · «Agregar otro gasto» en el aviso tras guardar.
6. **GRU-26** · «Deshacer» unos segundos en el aviso de pago guardado, solo si no dejó un registro en tus cuentas (D6).

## Cómo se sabe que está bien

- Bruno apunta por Ana un pago de S/ 50 a Carla; Carla lo confirma en la web y la deuda se cierra. Mientras tanto se ve que lo apuntó Bruno.
- Pagas S/ 90 por tres eligiendo cuenta y tu saldo en la web baja S/ 90. El iPhone no lo duplica al sincronizar.
- Sin `web9_13` aplicado (`montar({ sinSql: true })`, molde en `webapp/test/paridad2-bandeja/montaje.ts`), el gasto queda en el grupo y el aviso dice que falta completarlo.
- Pruebas nuevas en `webapp/test/paridad2-grupos/`, y las de `webapp/` y `gateway/` en verde. Los dos tickets quedan en `tickets/done/`.

## Diseño y textos

- Capturas del ANTES, antes de tocar la UI, y del después, en `capturas/` y en la carpeta de entregas de la sesión.
- Referencias: Mobbin con Claude in Chrome (si no hay sesión, dilo en el cierre) y `~/Claude/referencias-ui/README.md`: `threads-2026-10-09-grupos/` (quién paga qué, barra para dividir) y `kargul-2026-10-07/` (pills de estado). Cítalas en el PR; no copies marcas ni pantallas.
- Textos en español neutro latinoamericano y en los 16 idiomas, en un archivo por área de `webapp/src/client/i18n/areas/` (molde: `bandeja-grupos.ts`). La app ya tiene casi todos: búscalos en `Yala/Resources/*.lproj/Localizable.strings` y reutilízalos. Copy nuevo: `docs/planning/BRAND-VOICE.md`.

## Entrega

Un solo PR hacia `2.4` en integración automática, con `Part of <card>`. Commits y PR sin firma de IA. Los tickets resueltos pasan a `tickets/done/` con `git mv`, `status: done` y una resolución breve. En «Despliegue» del PR: `web9_13` en staging y producción, después el gateway y después la web, y los aplica Dan. Termina con `/cerrar-total`.

## Qué NO hay que tocar

- Otros tickets de paridad y las funciones que no estén arriba. Puedes actualizar pruebas que fallen únicamente por estos cambios.
- No despliegues nada ni apliques SQL. No modifiques datos reales de usuarios.
- Las 12 decisiones de paridad de Jürgen del 29-dic (están en el encargo original) mandan sobre los tickets.
