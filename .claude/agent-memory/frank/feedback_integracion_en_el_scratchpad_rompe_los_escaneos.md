---
name: integracion-en-el-scratchpad-rompe-los-escaneos
description: Una copia de Yala en /private/tmp (scratchpad) hace caer ~19 escaneos de código de la unitaria por la ruta /tmp vs /private/tmp; compila la integración bajo /Users.
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Integración en el scratchpad rompe los escaneos"
---

Para probar varios PR juntos armé una integración local (`git worktree add` en el scratchpad + merge de los PR) y corrí
`YalaTests` entero. Cayeron 19 casos, todos escaneos de código que hallan la raíz del repo desde `#filePath`: el
compilador vio `/tmp/…` y el disco `/private/tmp/…`, y las rutas salían con un trozo de más (`…/int/pad/int/Yala/…`,
`/privateYala/App/…`). Ninguno era de la app (1-dic-2026, barrido antes de la build 14).

**Why:** 19 rojos falsos cuestan medirlos uno a uno, y tienen pinta de regresión real (censos de llamadores, `offenders`).

**How to apply:** la integración para la unitaria va bajo `/Users/…` (fuera de `tmp`); en el scratchpad vale para
interfaz y para el iPhone. Si ya corriste ahí, filtra los rojos por `no pudo abrirse` o un prefijo raro en la ruta antes
de tomarlos por reales.

**2026-12-22, otra vez:** la suite entera en una copia del worktree en el scratchpad dio 19 ficheros en rojo. 18 eran de la ruta y uno era real (una semilla nueva sin autorizar en `GroupCreateRoutingLogicTests`). Un rojo «por la ruta» no se descarta por parecerse a los otros: se repiten esas suites en el árbol real antes de sellar.
