---
id: 2026-12-03-compartido-categoria-elegida-por-ti
status: done
priority: medium
area: groups
created: 2026-12-03
updated: 2026-12-04
source: hallazgo h-73dcbb8c98 del lote E de 2.3.1; decisión A de Jürgen del 3-dic en la card tablero-compartido-tu-registro-sigue-la-categori-zulr
---

# Compartido: tu registro respeta la categoría que elegiste y sigue la nueva del grupo si no la tocaste

## Qué cambia para quien usa Yala

- Cuando alguien cambia la categoría de un gasto compartido —en «Editar» en tu teléfono o desde el de otro miembro—,
  tu registro de ese gasto **pasa a la categoría nueva si no la habías tocado**. Antes se quedaba siempre con la vieja.
- Si **la elegiste tú** (en tu registro, desde la Bandeja, con la edición múltiple, o desde un teléfono con una versión
  anterior), **se respeta**: el cambio del grupo no la toca.
- Vale para los dos casos: el gasto que pagaste tú (tu registro en tu cuenta) y el que pagó otro (tu parte en «Grupos»).
- Los registros de antes de esta versión conservan su categoría la primera vez; en cuanto una pasada del puente ve que ya
  tienen la del grupo, la apuntan y desde ahí la siguen.

## Cómo se arregló

- Campo nuevo `TransactionItem.subcategoryFromGroupID`: la categoría que **el grupo** le puso a tu registro. Si tu registro
  sigue teniendo esa, no la tocaste; si tiene otra, la elegiste tú. Solo lo escribe el puente: ningún sitio donde se edita
  una categoría necesita marcar nada.
- La regla es pura (`GroupBridgeChosenCategoryLogic`, estilo de la card 8933) y el puente la aplica en las tres pasadas que
  conservan tu registro (Caso A, Caso A con el puente apagado, Caso B) y al rehacerlo en otra cuenta o moneda, donde la
  categoría que elegiste ahora viaja con él.
- iCloud: `CD_subcategoryFromGroupID` (STRING, `CD_TransactionItem`) en los dos `.ckdb` de desarrollo; Production en
  `pendingProductionDeploy`.
- Nube de Yala: `tx_items.subcategory_from_group_id` (text, `since: 12`), manifest v12, apunte y reemisión al subir de
  versión, DDL de staging, migración `qa/cloud/g39_01_*` con su marcha atrás, tests del gateway a v12.

## Pruebas

- `YalaTests/CompartidoCategoriaElegida/`: la tabla de la regla; el puente en Caso A y B, con el cambio hecho aquí y
  desde otro teléfono (no la tocaste → sigue; la elegiste → se respeta; registro viejo; categoría que no existe aquí;
  rehacer en otra cuenta y moneda; pasada idempotente); y el canal v11/v12 (emisión, apunte, reemisión, dos teléfonos,
  compatibilidad con un teléfono v11).
- Suite unitaria entera en verde (17.608 casos); mutante «solo rellenar» muerto en 10 casos.
- Gateway: `npm test` en verde.

## Pendiente de Jürgen (no bloquea el merge; sí la publicación)

Orden: **esquema de iCloud a Production → migración `g39_01` → Worker v12 → publicar la app.** El paso a paso está en el
cuerpo del PR y en el informe de cierre. Hasta entonces, `scripts/asc-preflight.sh` frena la subida a TestFlight.

## Fuera, y por qué

- **Dos teléfonos que cambian la misma categoría a la vez** (tú eliges una y, antes de recibirla, tu otro teléfono sigue
  la nueva del grupo): gana la última escritura, como con cualquier otro campo, y el registro queda coherente (o tu
  elección, respetada en adelante, o la del grupo, que sigue). No se pierde nada que no se perdiera ya.
- Residual anterior a este cambio: si el puente lee vacía la categoría de tu registro porque aún no terminó de llegar
  (la relación a-uno de CloudKit sin espejo CSV, o una referencia colgada en Modo Nube), la rellena con la del grupo. Se
  cierra con un espejo de la categoría en `TransactionItem`.
- Las patas que deriva la receta de «tu parte en líneas» (Grupos B) siguen con la categoría de su línea, como antes.
