---
id: 2026-12-29-auditoria-paridad-app-web
status: done
priority: high
area: "web, app"
created: 2026-12-29
updated: 2026-12-29
source: Jürgen, 29-dic-2026 (YAL-820).
---
# Auditoría completa de diferencias entre la app y Yala web

**Entregable.** `docs/web-app/auditoria-paridad-2026-12-29/index.html`, que se abre sin conexión. La versión publicada: https://claude.ai/artifact/PBZ4vczeNhcMFcL28L9dUM (privada: la organización no permite compartir con enlace).

**Resultado.** 1,505 funciones revisadas en diez áreas. Hay 554 diferencias: 68 altas, 228 medias y 258 bajas. 286 existen en los dos lados y no hacen lo mismo, 223 solo están en la app y 45 solo en la web. Otras 30 solo puede hacerlas el iPhone y van aparte.

**Brechas de las auditorías de diciembre.** De 247, 101 están cerradas, 50 a medias y 96 siguen.

**Lotes.** 134 notas `tickets/backlog/2026-12-29-paridad-*.md`, cada una con sus arreglos, ejemplos, líneas de código y `toca`. Ninguna está en la cola. Orden propuesto: 22 de cifras y datos que no coinciden, 35 de funciones importantes, 68 del resto y 9 de lo que la web tiene y la app no.

**Cómo se comprobó.**

- Diez lecturas del código de los dos lados y una segunda, aparte, sobre todas las altas y medias. Se descartaron tres por falsas.
- 45 pantallas comparadas con capturas: la app (`Yala Dev`, simulador iPhone 17 Pro) y la web local en un ancho de celular. Dos fallos de la web salieron de ahí: el detalle de un registro cortado desde el calendario y los botones encimados de «Dividir una boleta».
- Pruebas de `webapp` (2,137) y de `mcp` (392, con los casos de paridad), en verde.

**Límites.**

- La misma cuenta no se comparó en la app y en la web con datos reales. Se usaron las pruebas de paridad, que el encargo admite como alternativa, y staging solo para leer.
- Los textos se compararon sobre todo en español.
- El Flujo de caja entró en la web (PR 1764) durante la auditoría. Se compara esa versión; falta aplicar `webapp/supabase/web8_04_flujo_lectura.sql` y desplegar.
- El tamaño de los lotes es una estimación gruesa.

**Encontrado aparte.**

- Grupos no carga en la web de staging: `tickets/backlog/2026-12-29-web-grupos-staging-503.md`.
- En el simulador, «Para decidir hoy» de Estadísticas enseñó dos veces el mismo consejo («Te pasaste en Salidas con amigos»). Se vio en una captura con datos de prueba; la causa no se miró.
