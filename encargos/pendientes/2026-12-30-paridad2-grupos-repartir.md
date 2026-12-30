Yala
# Grupos en la web: repartir de cuatro formas, categoría y otra moneda (continuación 1 de 2)
---
card: YAL-902
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/paridad2-grupos
toca: webapp/src/client/app/Grupos.tsx, webapp/src/client/app/GrupoGestion.tsx, webapp/src/client/app/RepartoGasto.tsx, webapp/src/client/app/grupos-detalle.css, webapp/src/client/app/api.ts, webapp/src/client/i18n/areas/grupos-reparto.ts, webapp/src/worker/groupsWrite.ts, webapp/src/worker/groups.ts, webapp/test/paridad2-grupos/, tickets/backlog/2026-12-29-paridad-grupos-repartir-de-otras-formas.md, tickets/done/2026-12-29-paridad-grupos-repartir-de-otras-formas.md
---

## Contexto

Escrito el 2026-12-30 por la sesión `paridad2-grupos`, que se cortó por compactaciones (ADR-152 de casa). Dejó hecha y probada la parte del servidor de YAL-853. Este encargo la lleva a las pantallas de Yala web para el ticket del reparto. La continuación 2 (confirmar pagos y dejarlo en tu cuenta) va después, porque toca los mismos ficheros.

## Lo que ya está hecho (PR de YAL-853, en `2.4`)

Léelo en este orden: `encargos/lanzados/2026-12-29-paridad2-grupos.md`, sección «Paso 0» (D1–D11, ya decididas: no se reabren), y luego:

- **`shared-core/src/logic/groupSplitModes.ts`**: los cuatro repartos con las reglas del iPhone. `repartir`, `loQueFalta`, `pistaDe`, `importesDe`, `quienesParticipan`, `cambiarDeModo`, `valoresGuardados`, `numeroEscrito`. Las claves van en el orden de la app (`enOrden`). Probado en `webapp/test/paridad2-grupos/repartos.test.ts`.
- **`gateway/src/web/groupsWriter.ts`**: `addWebExpense` y `editWebExpense` aceptan `parts` + `split` (`exact` · `percentage` · `shares`) y `category` (al editar, `null` la quita); cualquiera de las 54 monedas; `confirmWebSettlement`, expuesta en `gateway/src/worker.ts` como `confirmSettlement(token, {groupId, id})`. Al editar sin tocar el reparto, manda las partes guardadas sin `split`: así su tipo no cambia. Rechazos nuevos: `invalid`/`category`, `not_allowed`/`receiver`.
- **`webapp/supabase/web9_13_paridad_grupos.sql`** con su marcha atrás y su prueba (`bash webapp/test/paridad2-grupos/sql/correr.sh`): editar con cuatro repartos y categoría, `web_confirm_group_settlement`, `web_group_expense_account`, `web_group_settlement_account`. **No está aplicado en ningún entorno**: lo aplica Dan. La web no puede romperse sin él (D9).

Nada de esto se ve todavía: el Worker de la web y las pantallas no lo usan.

## Qué se pide

Resolver entero `tickets/backlog/2026-12-29-paridad-grupos-repartir-de-otras-formas.md`:

1. **GRU-05** · Selector de reparto con cuatro modos (Partes iguales, Monto exacto, Porcentaje, Proporciones) al crear y al editar. En iguales, casillas y «Seleccionar todos»; en los otros, un campo por persona con su pista, el importe que le toca debajo del nombre (en exacto se omite) y una insignia: balanceado, restante o excedido. No se guarda si no cuadra. Al cambiar el importe se conserva el modo (D3).
2. **GRU-07** · Selector de categoría al crear y al editar. Reutiliza `SelectorCategoria` (`apuntar/SelectorCategoria`) y `useCategorias()`. Se guarda el nombre de la subcategoría, no su id.
3. **GRU-09** · Las 54 monedas en gasto y pago, primero las que usa el grupo (`MONEDAS` está en `GrupoGestion.tsx`).
4. **GRU-25** · En Saldar, al cambiar de moneda el importe vuelve a la deuda entera convertida, solo si el grupo ve las deudas en una sola moneda (`unaSolaMoneda`). `estadisticasDe` de `groups.ts` solo manda tasas de las divisas usadas: amplíalas a las 54 sin romper las pruebas que comparan `tasas`. «Personas» usa la misma hoja y hoy no recibe `tasas` ni `unaSolaMoneda`.
5. **GRU-58** · En un grupo de dos, opciones rápidas: pagaste tú o pagó la otra persona, a partes iguales o todo de uno. Todas guardan `equal` con quien participa; «Más opciones» abre el reparto completo.

En el Worker: `groupsWrite.ts` (`parseExpense` exige hoy `participantes`; `parseExpenseEdit`, `writeErrorResponse`) tiene que aceptar partes con su modo y la categoría, y `groups.ts` (`gastoDe`) devolver el `split_type` guardado para reabrir el gasto en su modo con `valoresGuardados`.

**Cuidado con:** `BandejaCompartir.tsx` y `DividirBoleta.tsx`, que usan `ExpenseSheet` y `divisas`; y `repartoAlEditar`, cuyas pruebas de GRU-03 y GRU-04 (`webapp/test/paridad-grupos/repartos.test.ts`) deben seguir pasando.

## Cómo se sabe que está bien

- Cena de S/ 100 al 70 % Ana y 30 % Bruno: 70 y 30. Al cambiarla a S/ 120: 84 y 36.
- Una cena de S/ 120 apuntada en la web sale en su categoría, no en «Sin categoría», en Estadísticas del grupo.
- En un grupo en soles se apunta una cena de US$ 40.
- Debes S/ 380, cambias a USD y propone unos US$ 100.
- Pagaste S/ 40 que eran todos de Ana: un toque.
- Pruebas nuevas en `webapp/test/paridad2-grupos/`, y las de `webapp/` y `gateway/` en verde. El ticket queda en `tickets/done/`.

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
