# Leer y registrar devoluciones de gastos desde ChatGPT y Yala IA
---
card: YAL-932
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
depende: Yala/devoluciones-e-mi-parte-web
toca: Yala/Services/Chat/FullFinancialContextBuilder.swift, shared-core/src/toolCore.ts, shared-core/src/logic/summary.ts, mcp/src/tools.ts, mcp/src/writeTool.ts, mcp/src/inboxTool.ts, gateway/src/ai/tasks.ts, webapp/src/worker/lecturas/resumenParaIA.ts, Web/src/i18n/translations.ts, YalaTests/DevolucionesEConector/, mcp/test/devoluciones-e-conector/, tickets/backlog/2026-12-30-devoluciones-e-conector.md, tickets/done/2026-12-30-devoluciones-e-conector.md, tickets/backlog/implementar-devoluciones-de-gasto.md, tickets/done/implementar-devoluciones-de-gasto.md
---

## Contexto

Encargo escrito el 2026-12-30. Trabajo para la versión 2.4; la base es `origin/2.4` y el PR va a `2.4`. Esta es la sesión 15 de 15. Duración prevista: unas 2 horas.

Jürgen pagó S/ 100 con tarjeta, solo S/ 15 eran suyos y le yapean S/ 85. Esos S/ 85 no cuentan como ingreso y la categoría cuenta S/ 15. El 30-dic a las 10:29 (Lima) dictó la propuesta E, y a las 11:07 (Lima) la eligió (decisión 01MB3VAPQRR8BBCAAPNGYE0TAQ). A, B y C se descartan.

Lo decidido, que no se vuelve a abrir:
- No hay detección automática de yapes. El registro del gasto queda intacto, sin ningún menú debajo.
- Al crear un ingreso, a mano o desde la Bandeja, y al revisar un ingreso, debajo de las subcategorías de ingreso aparece un botón grande y destacado: «Devolución de un gasto registrado».
- El botón abre un buscador completo, con filtros flexibles para encontrar cualquier registro de hoy o de hace meses.
- Al elegir el gasto, el ingreso queda con la subcategoría especial «Devolución de gasto», el nombre recomendado por la sesión de propuestas.
- El gasto muestra «Mi parte»: el total, lo devuelto y lo que te queda. Categorías, presupuestos, Estadísticas y Panel cuentan solo «Mi parte».
- La web tiene paridad completa.

Lee primero el ticket `tickets/backlog/implementar-devoluciones-de-gasto.md` (reglas 1 a 13 de la E) y `.claude/rules/ingreso-gasto.md`. El ticket original tenía 10 piezas pensadas para A y después se amplió con la E; siguen solo las reglas de la E.

La sesión anterior es `devoluciones-e-mi-parte-web` («Mostrar «Mi parte» de los gastos con devoluciones en la web»). Lee su PR y su card para ver el contrato y las decisiones que dejó.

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

## Qué se pide

1. Pieza 12. El conector de ChatGPT y Yala IA deben responder con las mismas cifras: una devolución enlazada no es ingreso y la categoría cuenta solo «Mi parte», en la fecha del gasto. Al consultar un gasto con devoluciones, pueden mostrar el total, lo devuelto y «Mi parte»; al consultar la devolución, muestran «Devolución de gasto» y el gasto correspondiente.
2. Solo si la persona lo pide explícitamente (por ejemplo, «registra que Ana me yapeó 30 del delivery»), el conector puede preparar la devolución enlazada al gasto que la persona indique, y la persona confirma antes de guardar. Si hay varios gastos posibles, se le muestran para que elija.
3. No detectes yapes automáticamente ni cambies registros existentes por iniciativa de la IA.
4. Al terminar, mueve `tickets/backlog/implementar-devoluciones-de-gasto.md` a `tickets/done/implementar-devoluciones-de-gasto.md` si todas las piezas anteriores están hechas; si queda algo, déjalo anotado.

## Reglas comunes

- Si agregas textos visibles, van en los 16 idiomas. Si el cambio necesita un fragmento de cobertura, agrégalo en `qa/coverage/devoluciones-de-gasto/`.
- Las pruebas nuevas van en `mcp/test/devoluciones-e-conector/`.
- Al cerrar, deja la nota de esta pieza en `tickets/done/2026-12-30-devoluciones-e-conector.md` con `status: done` y su resolución. Si creaste antes `tickets/backlog/2026-12-30-devoluciones-e-conector.md`, muévelo.
- Simuladores: puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, mira `xcrun simctl list devices booted`. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador. Al terminar, apaga y limpia solo lo que tú encendiste.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Todo texto para personas va en español neutro latinoamericano.
- Toca el conector `mcp/`, `shared-core/` y posiblemente `gateway/`. Anota en «Despliegue» del PR y en el cierre qué hay que desplegar: el despliegue se le pasa a Dan después del merge. La política de privacidad sale con la 2.4.
- Si cambia qué datos se mandan a una IA, actualiza la política de privacidad (componente `Web/src/components/PrivacyPage.astro` y `Web/src/i18n/translations.ts`) en todos sus idiomas y anótalo en el PR. La web y la política salen a producción con la 2.4.
- Había otras sesiones vivas o en cola que tocan algunos de estos archivos: arreglo-pr-1798-conflicto-1, boleta-ia-dictado-y-descuento. Conserva sus cambios que ya estén en la base.

## Qué NO hay que tocar

- No implementes A, B ni C. Nada de detección automática de yapes, preguntas de la Bandeja ni menú nuevo debajo del gasto.
- No cambies cómo se calculan los saldos de las cuentas ni el comportamiento de los gastos de grupo.
- No despliegues nada, no apliques SQL en ningún entorno y no modifiques datos reales. No toques tickets ni archivos de otras sesiones.

## Cómo se sabe que está bien

Con S/ 100 y S/ 85 devueltos, el conector y el contexto de Yala IA informan S/ 15 de gasto y no cuentan los S/ 85 como ingreso. Una devolución pedida por chat solo se guarda tras confirmar. Pasan las pruebas del conector y las de paridad.

Compila y ejecuta las pruebas relacionadas y la suite que corresponda antes del PR.

## Ramas y cierre

Trabaja sobre la rama base `origin/2.4`. No esperes el CI ni el merge de otros PR. Justo antes de abrir tu PR, haz `git fetch origin` y un solo rebase sobre `origin/2.4`; después compila o prueba una vez.
Si al arrancar `origin/2.4` todavía no tiene el cambio de la sesión anterior de esta cadena, que necesitas para construir, incorpora a tu rama una sola vez los commits de `origin/encargo/devoluciones-e-mi-parte-web`, sin esperar. Explica en el PR de cuál continúa. En el rebase final, parte de `origin/2.4` conservando solo lo que falte.
Commits y PR sin firma de IA: nada de `Co-Authored-By`, «Generated with» ni menciones a Claude u otra IA. Pon `Part of YAL-932` en el cuerpo del PR.
Deja un solo PR en auto-merge y termina con `/cerrar-total` cuando el trabajo esté completo, según el modo de la sesión. Si una decisión vital lo impide, sigue las reglas de cierre de tu modo. Marca con `BLOQUEANTE:` solo lo que impida seguir.

## Paso 0 — decisiones

> Resueltas en la sesión (lanzada, semi): ninguna es vital. Se discuten en el PR.

**D1 · ¿Hay que cambiar las cifras?** → No: desde YAL-921 y YAL-922 el resumen, los presupuestos y el contexto de Yala IA ya cuentan solo «Mi parte» en la fecha del gasto. Aquí se fija con pruebas y se añade lo que faltaba: que un movimiento suelto diga que es un gasto con devoluciones o una devolución.

**D2 · ¿Cómo lo dice `buscar_movimientos`?** → El gasto lleva `devoluciones: { total, devuelto, mi_parte }` y la devolución, `tipo: "devolucion_de_gasto"` y `devolucion_de: { id, nombre, fecha }`. Un movimiento sin unión sale igual que antes. Lo usan el conector y Yala IA en la nube; la web tiene su propia marca y no lo recibe.

**D3 · ¿Cómo se confirma una devolución pedida por chat?** → Como todo lo que apunta una IA: queda como borrador en la Bandeja, con el gasto ya elegido, y se guarda al tocar «Guardar». El conector sigue sin escribir en los datos de la persona.

**D4 · ¿Cómo se indica el gasto?** → `devolucion_de`, con el `id` de `buscar_movimientos` o con palabras («delivery»). Con varios gastos posibles no se crea nada y vuelve la lista para elegir; con ninguno, un error claro. Nunca se elige por monto ni por fecha.

**D5 · ¿Y el registro por chat dentro de Yala IA?** → Sigue creando un ingreso normal: el punto 2 del encargo habla solo del conector y el ticket deja el chat sin el botón. Yala IA sí contesta con «Mi parte».

**D6 · Posible duplicado** → Si el yape ya está en la Bandeja o guardado, no se crea otro: se avisa y se explica cómo marcar el que ya existe.

**D7 · ¿Tocar lo que está fuera del `toca:`?** → Lo imprescindible para que el gasto elegido llegue a la Bandeja: la cola del gateway (`connector/store.ts`) y la recogida en el iPhone (`BankEmailClient`, `AIConnectorDraftLogic`, `BankEmailDraftService`).
