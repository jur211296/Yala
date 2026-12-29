Yala
# Auditoría completa de diferencias entre la app iOS y Yala web
---
card: YAL-820
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
toca: docs/web-app/auditoria-paridad-2026-12-29/, tickets/done/2026-12-29-auditoria-paridad-app-web.md
---

## Contexto

Escrito el 2026-12-29. Lo pidió Jürgen el 29-dic a las 09:38: «identificar qué cosas se pueden hacer en la app y no en la web o viceversa, cualquier funcionalidad que no sea idéntica o no haga lo mismo, por más pequeña que sea, elevarla. Quiero tener el panorama completo.»

Ya hubo auditorías anteriores: `docs/web-app/auditoria-2026-12-16/` y `docs/web-app/auditoria-post-lotes-2026-12-17/`. Desde entonces entraron varios lotes de paridad y, el 28-dic, las 14 piezas del rediseño de app.yala-app.pe (PRs #1751 a #1766). La pieza de Flujo de caja (PR #1764) estaba por terminarse. Parte de cero sobre `origin/2.4` al día y usa las auditorías viejas solo como lista de control. Marca qué brechas viejas ya se cerraron y cuáles siguen.

Código: la app está en `Yala/`, la web en `webapp/src/client/` y `webapp/src/worker/`, y el conector de IA en `mcp/`.

## Qué se pide

1. **Inventario completo de la app.** Todas las pantallas, hojas, menús, acciones, ajustes, atajos, widgets, notificaciones, estados vacíos, validaciones, cálculos y reglas (redondeo, monedas, «≈», fechas, día de cobro, cuotas, grupos y división, presupuestos, metas, flujo de caja, Bandeja, importación, conciliación, búsqueda, filtros, exportar, idiomas, accesibilidad). Sácalo del código, no de la memoria.
2. **Lo mismo en la web.**
3. **Comparación fila por fila.** Para cada función, indica si existe en los dos, solo en la app o solo en la web. Si existe en los dos, indica si hace exactamente lo mismo: los mismos datos, la misma cuenta, el mismo texto, los mismos límites, el mismo orden y las mismas opciones. Eleva cualquier diferencia, por pequeña que sea, incluidas las de textos y formato de cifras.
   - Cuando haya una cuenta de por medio, compárala con datos reales de staging (cuenta de prueba de `test@yala-app.pe`) o con las pruebas golden de paridad que ya existen.
   - Lo que no se pueda hacer en la web por una razón técnica (Apple Pay, Live Activities, widgets, Siri), sepáralo como «no aplica» y di por qué. Aun así, menciona si la web podría ofrecer algo equivalente.
4. **Evidencia.** Cada diferencia lleva el archivo y la línea en los dos lados y, si se ve en pantalla, una captura de cada lado:
   - Web local o staging.
   - Simulador de la app con `origin/2.4`. Permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP (tope: 2 simuladores en la Max, 1 en la Mini).
   - Antes de usar una captura, revísala: nada de textos encimados ni capturas viejas reutilizadas.
5. **Prioridad.** Clasifica cada diferencia:
   - **Alta:** el usuario ve números o resultados distintos, o no puede hacer algo importante.
   - **Media:** falta una función.
   - **Baja:** detalle de texto o formato.
   Propón cómo agruparlas en lotes de 4 a 6 arreglos chicos, de unas 2 horas y con un `toca` de hasta unos 15 archivos cada uno. Deja una nota en `tickets/backlog/` para cada lote propuesto. Puedes ampliar el `toca:` con esas notas, una por archivo.
6. **Entregable visual (regla de Jürgen).** El informe se entrega como un artifact visual de Claude, interactivo y en lenguaje de usuario, no como Markdown ni PDF. Debe incluir un resumen arriba (cuántas diferencias hay de cada prioridad), una tabla filtrable por área y por prioridad, las capturas lado a lado y los lotes propuestos. Deja una copia en `docs/web-app/auditoria-paridad-2026-12-29/` (con `index.html` y capturas) y el link del artifact en el cierre.
7. **Cierre.**
   - Commits y PR sin firma de IA (el hook la rechaza). La nota va en `tickets/done/2026-12-29-auditoria-paridad-app-web.md`.
   - Termina con `/cerrar-total` (cierre autónomo).
   - Al cerrar, apaga los simuladores que usó esta sesión y borra el DerivedData de su worktree.

## Qué NO hay que tocar

- No cambies código de la app, de la web, del gateway ni del conector.
- No despliegues nada.
- No escribas datos en producción.

## Cómo se sabe que está bien

- Cada pantalla y acción de los dos lados aparece en el inventario, con su veredicto.
- Cada diferencia tiene evidencia y prioridad, y está asignada a un lote propuesto.
- El artifact y la copia en el repo están listos, y el PR se puede mergear.

## Paso 0 — decisiones

> Resueltas en semi: ninguna es vital. Se discuten en el PR.

**D1 · ¿Qué se compara?** → `origin/2.4` en `fbfa760ba` (app 2.4 build 10 y la web con 13 de las 14 piezas del rediseño). Flujo de caja (PR 1764) está sin mergear: se marca como «viene en camino» y se audita desde su rama, aparte.
Por qué: el encargo pide `origin/2.4`. Alternativa descartada: auditar como hecho lo que no ha entrado.

**D2 · ¿Cuándo dos cosas son «iguales»?** → Mismos datos, misma cuenta, mismas opciones, mismos límites, mismo orden y mismo texto. Un cambio de disposición (columnas, hoja al costado) no es una diferencia si se llega a lo mismo. Alternativa descartada: contar la maquetación, que llenaría la tabla de ruido.

**D3 · ¿Cómo se lee medio millón de líneas?** → Diez áreas, un lector por área con el mismo formato de salida, y una segunda pasada que intenta tumbar cada hallazgo alto y medio contra el código. Lo que no se sostiene se quita.
Por qué: un inventario de memoria no vale y una sola pasada deja falsos positivos.

**D4 · ¿Con qué datos se comparan las cuentas?** → Las pruebas golden de paridad que ya existen, más lectura de staging con la cuenta de prueba. Sin escribir nada.

**D5 · ¿Capturas?** → La web, en local con el Worker real y datos inventados; la app, en un simulador con sus datos de demostración. Los datos no son los mismos a los dos lados: la captura enseña la función, no la cifra. Estamos en la Mini: un simulador.

**D6 · ¿Dónde van los lotes?** → Una nota por lote en `tickets/backlog/`. Los lotes no se encolan ni llevan card: decide Jürgen.
