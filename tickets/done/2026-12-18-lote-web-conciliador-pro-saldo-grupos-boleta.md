---
id: 2026-12-18-lote-web-conciliador-pro-saldo-grupos-boleta
status: done
priority: medium
area: web
created: 2026-12-18
updated: 2026-12-18
card: YAL-602
source: encargo 2026-12-18-lote-web-conciliador-pro-saldo-grupos-boleta (hallazgos de la noche del 17 al 18-dic; lote autorizado por Jürgen el 18-dic, decisión t2469u; regla del conciliador, decisión t2470u). Cierra también YAL-596 y YAL-564.
---

# Yala web: conciliador con 1 gratis al mes y Pro después, saldo inicial al crear cuenta y aviso si falla un envío de grupo con la hoja cerrada

## Qué cambia para quien usa Yala web

- **Conciliar con tu banco (YAL-602).** Sin Yala Pro tienes **una conciliación gratis por mes** (mes calendario de tu zona horaria). La hoja lo dice con la insignia «1 gratis». Desde la segunda del mismo mes, en lugar de la subida del PDF sale el **candado de Yala Pro**: qué es, que con Pro concilias todas tus cuentas sin límite, el día en que vuelve la gratis («llega el 1 de febrero») y que Pro se activa en el iPhone. Con Pro, sin límite. Repetir la misma conciliación (otro PDF, otro intento) no gasta otra; una subida que no se lee tampoco cuenta.
- **Nueva cuenta con saldo inicial (YAL-596).** La hoja de Nueva cuenta trae el campo «Saldo inicial · PEN» (en una tarjeta, lo que debes en negativo). Ya no dice que el saldo inicial se pone desde el iPhone. Queda como en la app: un registro de ajuste «Saldo inicial» el día 1 del mes, en «Ajustes de saldo» si la tienes.
- **Grupos (YAL-564).** Si cierras la hoja de un gasto, un pago (en un grupo o a una persona), una edición, un grupo nuevo, los ajustes, un borrado o una boleta mientras se envía, y el envío falla, sale un aviso abajo, en cualquier pantalla: «No se guardó · Nuevo gasto — Cena en Pachapapa · S/ 86.40 — por qué», con **Reintentar** (mismo id: no duplica) y cerrar. Antes no se veía nada y parecía guardado. La parte que va a la Bandeja desde una boleta avisa sin «Reintentar», porque reenviarla podría duplicarla.

## Qué se tocó

- Conciliador: `webapp/src/worker/conciliador.ts` (cupo de la gratis del mes, ruta nueva `POST /api/conciliador/usar`, freno en `analizar` y `aplicar` con 403 `requiere_pro` + `vuelve`), `webapp/src/worker/rutasEscritura.ts` (la ruta), `webapp/src/client/app/Conciliador.tsx` (insignia, candado, gasta la gratis al comparar), `webapp/src/client/app/api.ts`, `webapp/src/client/app/conciliador.css`, `webapp/src/client/i18n/areas/conciliador.ts` (16 idiomas, textos de la app `conciliador.pro.*` donde existen).
- Conteo: `gateway/migrations/0011_conciliador_web_uso.sql` (tabla `conciliador_web_uso` en la D1 del gateway, la misma donde ya se lee el plan).
- Saldo inicial: `webapp/supabase/web8_01_saldo_inicial_cuenta.sql` y `web8_01_rollback.sql` (función `web_set_initial_balance`), `webapp/src/worker/escrituraCatalogos.ts` (escribe el saldo tras crear la cuenta), `webapp/src/worker/escrituraPersonal.ts` (la función en la lista cerrada de salida), `webapp/src/client/app/CuentaDetalle.tsx` (el campo; la hoja vive ahí), `webapp/src/client/app/api.ts`, `webapp/src/client/i18n/areas/cuentas.ts`.
- Grupos: `webapp/src/client/app/envioDesdeHoja.ts` (nuevo: la lógica, sin JSX, para poder probarla), `Grupos.tsx` (gasto, pago y el componente del aviso), `GrupoGestion.tsx` (grupo nuevo, ajustes, editar y borrar gasto), `DividirBoleta.tsx`, `Shell.tsx` (pinta el aviso), `grupos-detalle.css`, `webapp/src/client/i18n/areas/grupos.ts`.
- Pruebas: `webapp/test/lote-web-conciliador-cuentas-grupos/` (37 nuevas), `test/idiomas.test.ts` (dos textos iguales al español a propósito), `test/escritura-personal/base.test.ts` (la ruta nueva en la lista).
- Arreglo aparte: 4 ficheros de `webapp/test/paridad/` tenían la hora fija en el 18-dic 15:00 UTC y `jose` comprobaba la sesión con la hora real: desde las 16:00 UTC fallaban 27 pruebas y tumbaban el CI de cualquier PR. Se fija `Date` en esas pruebas.

## Para Dan: migraciones (no aplicadas, no desplegado nada)

1. **D1 del gateway, 0011.** Como dice `gateway/README.md`: `cd gateway && npx wrangler d1 migrations apply yala-gateway-staging --remote` y, después, `npx wrangler d1 migrations apply yala-gateway-production --env production --remote`. Marcha atrás: `DROP TABLE IF EXISTS conciliador_web_uso;`. Sin ella, la web no cuenta y deja conciliar como antes (por eso el Worker se puede desplegar antes).
2. **Supabase, web8_01.** Después de web6_01 y web7_05: primero staging, después producción, con `webapp/supabase/web8_01_saldo_inicial_cuenta.sql`; termina con `NOTICE web8_01 OK`. Marcha atrás: `web8_01_rollback.sql`. Sin ella, la cuenta se crea igual y la hoja dice «Cuenta creada. El saldo inicial no se guardó».
3. Desplegar el Worker de la web. El orden entre los tres no rompe nada.

## Decidido sin consultar

- El conteo vive en la D1 del gateway (junto al plan), no en Supabase: el Worker escribe sin pasar por RLS ni abrir otra función cerrada.
- Una conciliación = cuenta principal + primer día del período. Otra cuenta u otro período del mismo mes piden Pro.
- Se gasta al ir a enseñar la comparación (`usar`); si la página no lo llamó, guardar (`aplicar`) la gasta. `analizar` no gasta: un PDF que luego no se lee no cuenta.
- Sin la tabla o con la D1 caída, se deja pasar y se registra en el log (`web_conciliador_cupo`).
- El candado va dentro de la hoja, en el lugar de la subida (referencias de Mobbin: Bonsai, el candado en su sitio con beneficios; Canva, el aviso del cupo). Sin botón de compra: la web no vende.
- La subcategoría del saldo inicial se busca por su nombre sembrado en cualquiera de los idiomas («Ajustes de saldo», «Balance adjustment»…): la nube no guarda el papel `systemRole`. Si no existe, sin categoría.
- El saldo inicial va con el signo que escribe la persona (como el alta de la web); en una tarjeta, la nota pide la deuda en negativo.
- Si el saldo no se guarda, la cuenta queda creada y se dice; cambiar un saldo inicial sigue siendo del iPhone.
- El aviso de grupos cubre todas las hojas que guardan y se pueden cerrar, no solo las tres que nombraba el encargo.

## Saltado o asumido sin preguntar

- `webapp/src/worker/lecturas/plan.ts` y `webapp/test/paridad/conciliador.test.ts` estaban en el `toca:` y no hizo falta tocarlos.
- Ampliaciones fuera del `toca:`, todas puntuales: la migración 0011 del gateway, `api.ts`, `CuentaDetalle.tsx`, `escrituraPersonal.ts`, `rutasEscritura.ts`, `Shell.tsx`, `DividirBoleta.tsx`, `envioDesdeHoja.ts` (nuevo), dos CSS, `i18n/areas/grupos.ts`, `test/idiomas.test.ts`, `test/escritura-personal/base.test.ts` y los 4 ficheros de prueba del reloj.
- **Contradicción con la app:** el iPhone regala una conciliación para siempre (`conciliador.giftUsed`); la web, una por mes. Gana el encargo (decisión de Jürgen del 18-dic). Si la app debe pasar a «una al mes», es otra card.
- El revisor con checklist del gate no aplicó: el selector no disparó ningún ítem (solo mira la app iOS).

## Cómo se probó

- Webapp: `npm run typecheck`, `vite build` y `vitest` entero: 1895 en verde (63 ficheros), con 37 nuevas: cupo (primera gratis, repetir la misma, segunda pide Pro, cambio de mes en la zona de Lima, Pro sin límite, Pro vencido, sin tabla, dos pestañas a la vez, guardar sin `usar`), saldo inicial (escritura y campos, otra divisa, sin «Ajustes de saldo», cero, sin web8_01, entradas malas, SQL) y aviso (hoja abierta, hoja cerrada, reintentar, sin reintento, todas las hojas pasan por él).
- La prueba de las hojas falla con el `Grupos.tsx` de 2.4 (3 rojos) y pasa con el arreglo.
- `web8_01` en PostgreSQL 17 local con una base mínima: se aplica dos veces (verificación de permisos incluida), 16 casos OK (crea, reintento sin duplicar, ya tiene saldo, cuenta ajena, archivada, del sistema, otra divisa, monto cero, `account_ref` ajeno, columnas fuera de lista o de Grupos, id de otro registro, sin sesión) y la marcha atrás dos veces. Script y resultado: `~/Claude/entregas/2026-12-18-lote-web-conciliador-pro-saldo-grupos-boleta/prueba-web8_01/`.
- Gateway: `npm run typecheck` y `npm test` (1356 en verde).
- `/gate`: índices y los 39 pasos de `coverage-index` en verde; sin `.swift`, sin build ni simulador.

## Capturas (antes y después, claro y oscuro)

`~/Claude/entregas/2026-12-18-lote-web-conciliador-pro-saldo-grupos-boleta/evidencia/`: `antes-1/2/3-*` y `despues-1a-conciliador-gratis`, `despues-1b-conciliador-candado` (también celular), `despues-2-nueva-cuenta-saldo`, `despues-3-grupo-envio-fallido` (también celular). Sacadas con el Worker real y la nube falsa de las pruebas (`arnes/`).

## Lección

- Una prueba con la hora fija «hoy a las 15:00» es una bomba: en cuanto pasa una hora real, la sesión firmada con el reloj falso caduca para `jose`. O la hora fija está lejos en el futuro (como `1_800_000_000_000` en el resto), o se fija también `Date`.
- Un módulo de la web que importa `Shell.tsx` no se puede cargar en una prueba de Node (JSX al cargar `icons.tsx`): la lógica que haya que probar va en un `.ts` sin JSX.
