---
name: reference-xctrace-en-el-iphone-deja-ktrace-y-engana-el-cps
description: "Al medir en el iPhone 14 con xctrace: cada traza deja 1-3 GB fuera del .trace, los «cuadros por segundo» de un tramo salen bajos si hay ratos quietos, y por Wi-Fi no carga"
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "xctrace: basura de 1-3 GB y cps engañoso"
---

Medido el 2026-12-29 (YAL-845, iOS 27.2, Mini):

- `xctrace record --device` deja un `instruments*.ktrace` de 1-3 GB por traza en `$(getconf DARWIN_USER_TEMP_DIR)` y no lo
  borra: 66 GB en una tarde. En el iPhone quedan otros 1-2 GB hasta matar `DTServiceHub`. `disk-report.sh` no los ve.
- La mediana de cuadros por segundo de un tramo cuenta los ratos quietos (iOS no dibuja): Comparativa parecía ir a 28-31 y
  desplazando va a 55-57. Lo que vale es ms de tirón por segundo, el peor tirón y los cuadros **solo en movimiento**.
- A 30 cuadros clavados, mira el térmico antes que el código: en «Serious» iOS limita la pantalla.
- Una sesión larga por Wi-Fi no recarga: de 49 a 2 % de batería en 3 h, y lo último queda sin medir.

**Why:** casi publico como lenta una vista que va fluida, y la batería se acabó antes del arranque en frío.
**How to apply:** scripts con la limpieza y las métricas buenas en `docs/rendimiento/2026-12-29-iphone14/scripts/`. Mide
primero lo que el encargo nombra (arranque en frío incluido) y deja las comparaciones finas para el final.
