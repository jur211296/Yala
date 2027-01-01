# Marcar devoluciones de gastos desde un ingreso en la web
---
card: YAL-930
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
depende: Yala/devoluciones-e-web-sql
toca: webapp/src/client/app/apuntar/SelectorCategoria.tsx, webapp/src/client/app/Apuntar.tsx, webapp/src/client/app/apuntar/edicion.tsx, webapp/src/client/app/apuntar/borradorLocal.ts, webapp/src/client/app/apuntar/ElegirGasto.tsx, webapp/src/client/app/apuntar/elegir-gasto.css, webapp/src/client/app/BandejaDetalle.tsx, webapp/src/client/app/RegistrosFiltros.tsx, webapp/src/worker/lecturas/registros.ts, webapp/src/worker/rutas.ts, webapp/src/client/app/api.ts, webapp/src/client/i18n/areas/devoluciones-e.ts, webapp/test/devoluciones-e-ingreso-web/, tickets/backlog/2026-12-30-devoluciones-e-ingreso-web.md, tickets/done/2026-12-30-devoluciones-e-ingreso-web.md
---

## Contexto

Encargo escrito el 2026-12-30. Trabajo para la versión 2.4; la base es `origin/2.4` y el PR va a `2.4`. Esta es la sesión 13 de 15. Duración prevista: unas 2 horas.

Jürgen pagó S/ 100 con tarjeta, solo S/ 15 eran suyos y le yapean S/ 85. Esos S/ 85 no cuentan como ingreso y la categoría cuenta S/ 15. El 30-dic a las 10:29 (Lima) dictó la propuesta E, y a las 11:07 (Lima) la eligió (decisión 01MB3VAPQRR8BBCAAPNGYE0TAQ). A, B y C se descartan.

Lo decidido, que no se vuelve a abrir:
- No hay detección automática de yapes. El registro del gasto queda intacto, sin ningún menú debajo.
- Al crear un ingreso, a mano o desde la Bandeja, y al revisar un ingreso, debajo de las subcategorías de ingreso aparece un botón grande y destacado: «Devolución de un gasto registrado».
- El botón abre un buscador completo, con filtros flexibles para encontrar cualquier registro de hoy o de hace meses.
- Al elegir el gasto, el ingreso queda con la subcategoría especial «Devolución de gasto», el nombre recomendado por la sesión de propuestas.
- El gasto muestra «Mi parte»: el total, lo devuelto y lo que te queda. Categorías, presupuestos, Estadísticas y Panel cuentan solo «Mi parte».
- La web tiene paridad completa.

Lee primero el ticket `tickets/backlog/implementar-devoluciones-de-gasto.md` (reglas 1 a 13 de la E) y `.claude/rules/ingreso-gasto.md`. El ticket original tenía 10 piezas pensadas para A y después se amplió con la E; siguen solo las reglas de la E.

La sesión anterior es `devoluciones-e-web-sql` («Permitir que la web guarde las devoluciones de un gasto»). Lee su PR y su card para ver el contrato y las decisiones que dejó.

Cadena completa:
1. `devoluciones-e-presupuesto`: Corregir el presupuesto para que reste las devoluciones
2. `devoluciones-e-nube`: Guardar en la nube la unión entre gastos y devoluciones
3. `devoluciones-e-modelo-iphone`: Guardar y sincronizar las devoluciones en el iPhone
4. `devoluciones-e-calculo-iphone`: Calcular «Mi parte» de un gasto con devoluciones en el iPhone
5. `devoluciones-e-calculo-web`: Calcular igual «Mi parte» en la web y en el servidor
6. `devoluciones-e-buscador-iphone`: Crear en el iPhone el buscador de gastos para devoluciones
7. `devoluciones-e-filtros-iphone`: Agregar filtros completos al buscador de gastos en el iPhone
8. `devoluciones-e-ingreso-iphone`: Marcar un ingreso del iPhone como devolución de un gasto
9. `devoluciones-e-bandeja-iphone`: Marcar devoluciones al revisar ingresos de la Bandeja en el iPhone
10. `devoluciones-e-mi-parte-iphone`: Mostrar «Mi parte» en los gastos con devoluciones del iPhone
11. `devoluciones-e-editar-eliminar-iphone`: Conservar las devoluciones al editar, eliminar y exportar registros
12. `devoluciones-e-web-sql`: Permitir que la web guarde las devoluciones de un gasto
13. `devoluciones-e-ingreso-web`: Marcar devoluciones de gastos desde un ingreso en la web
14. `devoluciones-e-mi-parte-web`: Mostrar «Mi parte» de los gastos con devoluciones en la web
15. `devoluciones-e-conector`: Leer y registrar devoluciones de gastos desde ChatGPT y Yala IA

## Diseño

Antes de diseñar, mira `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas). Usa **Mobbin** como referencia y cita las referencias en el PR. La fuente de verdad es la **maqueta E** de `docs/propuestas/2026-12-30-devoluciones-de-gasto/` (`index.html`, `propuesta-e.js`, capturas `e1` a `e10`) y el artifact https://claude.ai/artifact/EfMbN5DDncrDLMPZbifAB7. Las propuestas A, B y C de esa misma carpeta están descartadas.

## Qué se pide

1. Pieza 10. Lleva a la web, con paridad completa, el flujo del iPhone: al crear un ingreso a mano, al editar o revisar un ingreso guardado y al revisar un ingreso de la Bandeja, debajo de las subcategorías de ingreso aparece el botón grande y destacado «Devolución de un gasto registrado».
2. Abre un buscador completo con todo el historial, búsqueda por nombre, nota y monto, y los mismos filtros combinables del iPhone: período (hoy, 7 días, 30 días, este mes, mes suelto, dos fechas), cuenta, categoría, necesidad y monto (incluido «Cerca de»). Filtros activos visibles, quitar uno y «Limpiar todo», estado sin resultados y hasta 3 sugerencias sin marcar.
3. Al elegir, el ingreso muestra «Devolución de gasto • <nombre del gasto>», la vista previa de «Mi parte» y el aviso si es de más. Nada se guarda hasta guardar. El borrador lo conserva.
4. Funciona en escritorio y en el celular, como la maqueta E. Sus filtros no cambian los de Registros.
5. Reusa sin modificar, siempre que puedas, `webapp/src/client/app/api.ts` y `RegistrosFiltros.tsx`: otras sesiones de la cola los están cambiando.

## Reglas comunes

- Textos nuevos en los 16 idiomas, en el archivo propio de `webapp/src/client/i18n/areas/` declarado. Si el cambio necesita un fragmento de cobertura, agrégalo en `qa/coverage/devoluciones-de-gasto/`.
- Las pruebas nuevas van en `webapp/test/devoluciones-e-ingreso-web/`.
- Al cerrar, deja la nota de esta pieza en `tickets/done/2026-12-30-devoluciones-e-ingreso-web.md` con `status: done` y su resolución. Si creaste antes `tickets/backlog/2026-12-30-devoluciones-e-ingreso-web.md`, muévelo.
- Simuladores: puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, mira `xcrun simctl list devices booted`. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador. Al terminar, apaga y limpia solo lo que tú encendiste.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Todo texto para personas va en español neutro latinoamericano.
- Usa el SQL de Supabase de la sesión anterior. Si cambias SQL, el gateway o el conector, anótalo: el despliegue o el SQL se le pasa a Dan después del merge. La web sale a producción con la 2.4, junto con la política de privacidad.
- Si cambia qué datos se mandan a una IA, actualiza la política de privacidad (componente `Web/src/components/PrivacyPage.astro` y `Web/src/i18n/translations.ts`) en todos sus idiomas y anótalo en el PR. La web y la política salen a producción con la 2.4.
- Había otras sesiones vivas o en cola que tocan algunos de estos archivos: paridad3-estadisticas-filtros, paridad3-bandeja, paridad3-grupos-lista, paridad3-personas-grupos, paridad3-perfil-ajustes, yal-902-repartir-gastos-de-grupo-de-cuatro-formas-en-la, arreglo-pr-1798-conflicto-1, arreglo-pr-1804-conflicto-1, paridad3-cuotas-compras. Conserva sus cambios que ya estén en la base.

## Qué NO hay que tocar

- No implementes A, B ni C. Nada de detección automática de yapes, preguntas de la Bandeja ni menú nuevo debajo del gasto.
- No cambies cómo se calculan los saldos de las cuentas ni el comportamiento de los gastos de grupo.
- No despliegues nada, no apliques SQL en ningún entorno y no modifiques datos reales. No toques tickets ni archivos de otras sesiones.

## Cómo se sabe que está bien

En escritorio y en celular se puede crear un ingreso manual, editar uno guardado y aprobar uno de la Bandeja como devolución de un gasto de hace meses encontrado con filtros combinados. Pruebas del Worker y del recorrido, y capturas.

Compila y ejecuta las pruebas relacionadas y la suite que corresponda antes del PR.

## Ramas y cierre

Trabaja sobre la rama base `origin/2.4`. No esperes el CI ni el merge de otros PR. Justo antes de abrir tu PR, haz `git fetch origin` y un solo rebase sobre `origin/2.4`; después compila o prueba una vez.
Si al arrancar `origin/2.4` todavía no tiene el cambio de la sesión anterior de esta cadena, que necesitas para construir, incorpora a tu rama una sola vez los commits de `origin/encargo/devoluciones-e-web-sql`, sin esperar. Explica en el PR de cuál continúa. En el rebase final, parte de `origin/2.4` conservando solo lo que falte.
Commits y PR sin firma de IA: nada de `Co-Authored-By`, «Generated with» ni menciones a Claude u otra IA. Pon `Part of YAL-930` en el cuerpo del PR.
Deja un solo PR en auto-merge y termina con `/cerrar-total` cuando el trabajo esté completo, según el modo de la sesión. Si una decisión vital lo impide, sigue las reglas de cierre de tu modo. Marca con `BLOQUEANTE:` solo lo que impida seguir.

## Paso 0 — decisiones

> Resueltas en la sesión (lanzada, semi): ninguna es vital; las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: lectura, buscador, botón y tarjeta son una sola función y ninguna sirve suelta. Alternativa descartada: partir buscador y formularios, que dejaría en la base código sin entrada.

**D2 · ¿Ruta nueva en `rutas.ts`?** → No. Otra sesión viva (`web-rediseno-12-reportes-flujo-de-caja`) lo está cambiando. El buscador entra por `/api/registros?para=devolucion`, que `registros.ts` despacha a `lecturas/elegirGasto.ts` (nuevo). Alternativa descartada: esperar a que esa sesión aterrice.

**D3 · ¿Filtrar en el servidor o en la página?** → En la página, con la lógica del iPhone portada pura. El servidor manda los gastos que se ofrecen por tandas de 1000, del más reciente al más antiguo; la primera se ve al momento y el resto llega detrás. Los filtros responden al toque y dan lo mismo que el iPhone. Mientras falten tandas no se dice «Ningún gasto coincide». Alternativa descartada: `condiciones` de PostgREST, que no busca palabra por palabra, no cuenta por mes y pide una lectura por toque.

**D4 · ¿Reusar `RegistrosFiltros.tsx`?** → Solo su hoja de estilos (`fil-*`). Le faltan «Hoy», el mes suelto y «Cerca de», y sus reglas de incluir y excluir son otras. No se toca.

**D5 · ¿Qué ve quien abre una devolución guardada?** → Un ingreso con su gasto, como en el iPhone. El detalle trae `devolucion` (el gasto y lo ya devuelto por otras). Mientras llega, no se puede guardar.

**D6 · ¿Dónde vive el gasto elegido en la Bandeja?** → En `BandejaDetalle`, por borrador y mientras la Bandeja esté abierta; no en `bandejaMotor.ts` ni en la nube. Un pendiente no tiene columna para eso: al aprobarlo se guarda. «Guardar cambios» no lo guarda, como en el iPhone.

**D7 · ¿Tocar lo que está fuera del `toca:`?** → Tres cosas: `lecturas/elegirGasto.ts` y `apuntar/gastosParaElegir.ts` (nuevos, lógica sin interfaz) y una línea en `simbolos.ts` para el icono `arrow.uturn.backward` que la sesión 12 dejó pedida.

**D8 · ¿Qué pasa al duplicar una devolución?** → La copia es un ingreso con el mismo gasto, a la vista y con su X. Por qué: dos devoluciones iguales del mismo gasto son el caso normal (Ana y Beto pagan lo mismo). Alternativa descartada: copiarla como gasto, que es lo que hacía la web al no conocer la unión.

**D9 · ¿Dónde va el botón?** → En el campo Categoría, debajo de los chips y de la lista de subcategorías, siempre a la vista en un ingreso. Con un gasto elegido, su tarjeta ocupa el sitio de la categoría, como en el iPhone. `SelectorCategoria.tsx` no se toca. Alternativa descartada: meterlo solo dentro de la lista desplegada, donde habría que abrirla para encontrarlo.
