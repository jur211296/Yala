---
id: 2026-12-16-web-app-metas
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-17-web-app-metas (lote 13 de 23 de la auditoría de Yala web contra la app, YAL-540)
---
# Yala web: Metas de ahorro en Planificación

Lote 13 de los 23 de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. La web no tenía Metas: lo que una
persona aparta para un viaje o su fondo de emergencia solo se veía en el iPhone.

## Qué se pide

- Un segmento «Metas» en Planificación, en lectura: lo que llevas, lo sin asignar, cada meta con su barra y cuándo
  llegas, y las cumplidas.
- El detalle de una meta: cuánto necesitas al mes, de qué cuentas sale y sus movimientos.
- El SQL que deja leer `savings_goals` al lector de la web, con su marcha atrás. No se aplica: lo aplica Dan.
- Sin ese permiso, el segmento dice que aún no está y el resto de Planificación funciona.

## Paso 0

En el encargo (`encargos/lanzados/2026-12-17-web-app-metas.md`), sección «Paso 0 — decisiones» (D0 a D9).

## Qué se hizo

- **Ruta nueva `/api/metas`** (`webapp/src/worker/lecturas/metas.ts`): lee las metas sin archivar, las cuentas que las
  llenan, sus registros y su TREA, y devuelve todo de una vez (lista y detalles). Sin permiso sobre `savings_goals`
  (42501, o la tabla aún no existe) responde 200 con `disponible: false`; otro fallo, 503 con «Reintentar».
- **El cálculo de la app, portado entero** (`metasCalculo.ts`, de `MetasCalculo.swift` y `MetasEntradas.swift`): en
  céntimos enteros, reparto mensual de lo que entra, sin asignar, baja de una cuenta, interés con la TREA, ritmo de los
  últimos 3 meses, mes en que llegas, cuánto necesitas al mes y tasa de ahorro.
- **Pantalla** (`Metas.tsx`, `metas.css`): cuarto chip de Planificación y cuarta tarjeta en «Más», con ícono de diana.
  Cifra «En tus metas» por divisa, aviso de lo sin asignar y de la baja (sin botón: repartir se hace en el iPhone),
  secciones Metas, Cuentas que llenan tus metas y Cumplidas. El detalle, a la derecha desde 1100 px y en hoja en el resto
  (`/metas/<id>`): dónde está, proyección en barras SVG con tabla para lectores de pantalla, frase de cuándo llegas,
  lo que recibe al mes y los movimientos.
- A 390 px los cuatro chips se aprietan para caber en una línea; en un idioma largo pasan a otra, como antes.
- Textos en `webapp/src/client/i18n/areas/metas.ts`, 16 idiomas: los de la app salen de `Metas24.strings`; 10 son de la
  web.
- **SQL** `webapp/supabase/web4_01_metas_lectura.sql` y `web4_01_rollback.sql`: SELECT y la política
  `mcp_reader_select_own` (solo filas propias) para `yala_mcp_reader`. Idempotente, aborta si la tabla no existe,
  comprueba que no da INSERT/UPDATE/DELETE. La marcha atrás quita política y permiso.

## Cómo se comprobó

- `npm run typecheck`, `npm test` (912, 47 nuevas en `test/metas.test.ts`) y `npx vite build`, en verde.
- Las pruebas pasan a vitest los casos de `MetasCalculoTests` y `MetasEntradasTests` con los mismos céntimos; y contra
  la nube falsa: cifras de una meta con saldo inicial, ingresos, un uso y un registro futuro; sin permiso, Metas dice
  que no está y Presupuestos, Pagos y Cuotas responden 200; sin `meta_ref` ni TREA se lee igual y se avisa al pie; con
  otro error, 503.
- Servidor de ejemplo con el Worker de verdad: Metas en claro y oscuro a 390, 820 y 1280 px, el detalle en hoja y al
  lado, el estado sin permiso y «Más».

## Quedó fuera

- Aplicar `web4_01` en staging y producción y desplegar el Worker: es de Dan. Hasta entonces, el chip dice que Metas
  aún no está en la web.
- Crear, editar, agregar, retirar o usar dinero de una meta: la web sigue en solo lectura.
