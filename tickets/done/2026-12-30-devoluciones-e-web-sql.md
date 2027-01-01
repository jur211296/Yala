---
id: 2026-12-30-devoluciones-e-web-sql
status: done
priority: high
area: "web"
created: 2026-12-30
updated: 2027-01-01
source: Piezas 10 y 11 de `implementar-devoluciones-de-gasto` (propuesta E, elegida por Jürgen el 30-dic-2026).
---
# Permitir que la web guarde las devoluciones de un gasto

Sesión 12 de 15 de la cadena de devoluciones (YAL-929). Solo el servidor de Yala web: las pantallas son las sesiones 13 y 14.

## Qué hace la web ahora

- Un ingreso se une a su gasto al crearlo, al editarlo o al guardarlo desde la Bandeja, y toma su categoría.
- «Quitar de este gasto» lo deja en «Reembolsos», o en la categoría que se elija.
- Al eliminar un gasto se elige: solo él, o él con sus devoluciones. Si no se dice, pasan a «Reembolsos».
- Las devoluciones siguen a su gasto cuando cambia de categoría, también al editar varios. Una elegida sin su gasto conserva la suya.
- Cada operación entra entera o no entra.

## Lo que usan las pantallas (sesiones 13 y 14)

| Ruta | Qué se manda | Qué responde |
|---|---|---|
| `/api/movimientos/crear`, `/editar` | `tipo: "ingreso"` y `devolucion_de: <gasto>`; `null` al editar lo quita | Gasto que no vale: 400 `devolucion_de` |
| `/api/bandeja/aprobar` | `devolucion_de` e `idioma` | Si algo cambió a la vez: 409 `cambio` |
| `/api/movimientos/devoluciones/ver` | `ids` | `quedan`, `siguen` y `reembolsos` |
| `/api/movimientos/borrar`, `/varios/borrar` | `devoluciones: "eliminar"` o `"soltar"` | Como antes |
| `/api/movimientos/varios/editar` | Lo mismo que antes | `siguen`: cuántas conservan la categoría de su gasto |

Con `devolucion_de: null` y `tipo: "gasto"`, la devolución pasa a ser un gasto. Sin `devolucion_de`, conserva su signo, como hasta ahora: la
pantalla que la enseñe tiene que mandarlo.

Sin el SQL aplicado, estas opciones contestan 409 `escritura_apagada` y el resto de la web sigue igual.

## Resolución

- **SQL:** `webapp/supabase/web9_35_devoluciones_de_gasto.sql` y su marcha atrás. Es el 35 porque `web9_30` ya es `paridad_sin_cuenta`.
- **Orden de despliegue (Dan):** `devoluciones_2_4` → gateway → `web9_35` → la web con la 2.4.
- El SQL cambia dos funciones de web6_01: si se vuelve a aplicar web6_01, hay que aplicar web9_35 otra vez.
- **Distinto del iPhone:** un ingreso que vino de un pago de grupo no se puede unir en la web, porque desde la base no se sabe si era un préstamo.
- **Distinto del iPhone:** si alguien tiene una «Reembolsos» en dos idiomas, la web usa la que creó Yala; el iPhone, la del idioma actual.
- Eliminar una subcategoría con sus registros borra también las devoluciones que están en ella, como en el iPhone.
- **Pruebas:** `webapp/test/devoluciones-e-web-sql/` (Worker) y `sql/correr.sh` (base temporal; no corre en el CI).
