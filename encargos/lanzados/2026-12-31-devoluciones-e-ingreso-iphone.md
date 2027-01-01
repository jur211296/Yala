# Marcar un ingreso del iPhone como devolución de un gasto
---
card: YAL-925
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
depende: Yala/devoluciones-e-filtros-iphone
toca: Yala/App/Views/Transactions/SubcategorySelectorSheet.swift, Yala/App/Views/Transactions/NewTransactionView.swift, Yala/App/ViewModels/NewTransactionViewModel.swift, Yala/App/Views/Records/Devoluciones/TarjetaDevolucionView.swift, Yala/App/ViewModels/NewRecordDraft.swift, Yala/App/Logic/NewRecordDraftStore.swift, YalaTests/DevolucionesEIngreso/, Yala/Utils/L10n+DevolucionesEIngresoIphone.swift, tickets/backlog/2026-12-30-devoluciones-e-ingreso-iphone.md, tickets/done/2026-12-30-devoluciones-e-ingreso-iphone.md
---

## Contexto

Encargo escrito el 2026-12-30. Trabajo para la versión 2.4; la base es `origin/2.4` y el PR va a `2.4`. Esta es la sesión 8 de 15. Duración prevista: unas 2 horas.

Jürgen pagó S/ 100 con tarjeta, solo S/ 15 eran suyos y le yapean S/ 85. Esos S/ 85 no cuentan como ingreso y la categoría cuenta S/ 15. El 30-dic a las 10:29 (Lima) dictó la propuesta E, y a las 11:07 (Lima) la eligió (decisión 01MB3VAPQRR8BBCAAPNGYE0TAQ). A, B y C se descartan.

Lo decidido, que no se vuelve a abrir:
- No hay detección automática de yapes. El registro del gasto queda intacto, sin ningún menú debajo.
- Al crear un ingreso, a mano o desde la Bandeja, y al revisar un ingreso, debajo de las subcategorías de ingreso aparece un botón grande y destacado: «Devolución de un gasto registrado».
- El botón abre un buscador completo, con filtros flexibles para encontrar cualquier registro de hoy o de hace meses.
- Al elegir el gasto, el ingreso queda con la subcategoría especial «Devolución de gasto», el nombre recomendado por la sesión de propuestas.
- El gasto muestra «Mi parte»: el total, lo devuelto y lo que te queda. Categorías, presupuestos, Estadísticas y Panel cuentan solo «Mi parte».
- La web tiene paridad completa.

Lee primero el ticket `tickets/backlog/implementar-devoluciones-de-gasto.md` (reglas 1 a 13 de la E) y `.claude/rules/ingreso-gasto.md`. El ticket original tenía 10 piezas pensadas para A y después se amplió con la E; siguen solo las reglas de la E.

La sesión anterior es `devoluciones-e-filtros-iphone` («Agregar filtros completos al buscador de gastos en el iPhone»). Lee su PR y su card para ver el contrato y las decisiones que dejó.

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

1. Pieza 6. Al crear un ingreso a mano y al revisar o editar un ingreso ya guardado, muestra debajo de las subcategorías de ingreso un botón grande y destacado: «Devolución de un gasto registrado». En la hoja a media altura va fijo al pie, visible siempre, como en la maqueta E. Abre el buscador de gastos.
2. `SubcategorySelectorSheet.swift` la usa una docena de pantallas: deja el botón apagado salvo cuando la pantalla lo active.
3. Al elegir el gasto, el ingreso se muestra como «Devolución de gasto • <nombre del gasto>», con la tarjeta del gasto elegido, la vista previa («Tu parte pasa de S/ 100.00 a S/ 70.00»), el aviso si devuelve de más y la posibilidad de cambiar el gasto o quitar la unión. No se guarda nada hasta «Guardar».
4. Por dentro, la devolución es un registro positivo real, en la cuenta donde llegó, con la subcategoría del gasto, para que una versión anterior la reste en la categoría correcta. «Devolución de gasto» es el nombre que se muestra; no agregues una subcategoría a la lista de la persona.
5. Conserva la elección en el borrador `NewRecordDraft`. Edita `NewRecordDraft.swift` y `NewRecordDraftStore.swift` para conservarla.
6. Si cambia la categoría del gasto al editarlo, sus devoluciones la siguen.
7. Un ingreso ya guardado se puede convertir al editarlo, abriendo Categoría.

## Reglas comunes

- Textos en los 16 idiomas, en un archivo nuevo y propio `Yala/Resources/<idioma>.lproj/DevolucionesEIngresoIphone.strings` y su acceso `Yala/Utils/L10n+DevolucionesEIngresoIphone.swift`, con el patrón de `Cuotas24.strings`. Si el cambio necesita un fragmento de cobertura, agrégalo en `qa/coverage/devoluciones-de-gasto/`.
- Las pruebas nuevas van en `YalaTests/DevolucionesEIngreso/`.
- Al cerrar, deja la nota de esta pieza en `tickets/done/2026-12-30-devoluciones-e-ingreso-iphone.md` con `status: done` y su resolución. Si creaste antes `tickets/backlog/2026-12-30-devoluciones-e-ingreso-iphone.md`, muévelo.
- Simuladores: puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, mira `xcrun simctl list devices booted`. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador. Al terminar, apaga y limpia solo lo que tú encendiste.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Todo texto para personas va en español neutro latinoamericano.
- Esta sesión no debería necesitar SQL ni cambios en el gateway. Si aun así toca el gateway o SQL de Supabase, anótalo en «Despliegue» del PR y en el cierre: el despliegue o el SQL se le pasa a Dan después del merge.
- Si cambia qué datos se mandan a una IA, actualiza la política de privacidad (componente `Web/src/components/PrivacyPage.astro` y `Web/src/i18n/translations.ts`) en todos sus idiomas y anótalo en el PR. La web y la política salen a producción con la 2.4.
- Había otras sesiones vivas o en cola que tocan algunos de estos archivos: paridad4-importar-columnas, rendimiento-arreglos-resto. Conserva sus cambios que ya estén en la base.

## Qué NO hay que tocar

- No implementes A, B ni C. Nada de detección automática de yapes, preguntas de la Bandeja ni menú nuevo debajo del gasto.
- No cambies cómo se calculan los saldos de las cuentas ni el comportamiento de los gastos de grupo.
- No despliegues nada, no apliques SQL en ningún entorno y no modifiques datos reales. No toques tickets ni archivos de otras sesiones.
- El formulario de un gasto nuevo: se guarda igual que hoy y no lleva ningún menú debajo.

## Cómo se sabe que está bien

Crear un ingreso manual de S/ 85 y marcarlo como devolución de un gasto de S/ 100 guarda la unión y deja «Mi parte» en S/ 15; editar un ingreso guardado permite lo mismo. Cancelar no guarda nada. El botón no aparece en favoritos, pagos planificados, edición múltiple ni chat. Pruebas y capturas del recorrido.

Compila y ejecuta las pruebas relacionadas y la suite que corresponda antes del PR.

## Ramas y cierre

Trabaja sobre la rama base `origin/2.4`. No esperes el CI ni el merge de otros PR. Justo antes de abrir tu PR, haz `git fetch origin` y un solo rebase sobre `origin/2.4`; después compila o prueba una vez.
Si al arrancar `origin/2.4` todavía no tiene el cambio de la sesión anterior de esta cadena, que necesitas para construir, incorpora a tu rama una sola vez los commits de `origin/encargo/devoluciones-e-filtros-iphone`, sin esperar. Explica en el PR de cuál continúa. En el rebase final, parte de `origin/2.4` conservando solo lo que falte.
Commits y PR sin firma de IA: nada de `Co-Authored-By`, «Generated with» ni menciones a Claude u otra IA. Pon `Part of YAL-925` en el cuerpo del PR.
Deja un solo PR en auto-merge y termina con `/cerrar-total` cuando el trabajo esté completo, según el modo de la sesión. Si una decisión vital lo impide, sigue las reglas de cierre de tu modo. Marca con `BLOQUEANTE:` solo lo que impida seguir.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, modo nocturno): las recomendaciones se dan por buenas. Ninguna es vital. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí: el botón del selector, la tarjeta y el guardado del formulario.

**D2 · ¿Sobre qué se construye?** → Sobre la rama de los filtros (PR 1853), que aún no está en `2.4`. En la incorporación final queda solo lo de esta sesión.

**D3 · ¿Dónde vive el gasto elegido?** → En el formulario, aparte de la subcategoría. Elegir una subcategoría lo quita, y elegirlo quita la subcategoría. Alternativa descartada: poner la subcategoría del gasto en el ingreso desde ya, porque favoritos y recurrentes la copiarían.

**D4 · ¿Quién abre el buscador?** → El formulario, al cerrarse Categoría. Así «Cambiar el gasto» usa el mismo camino y solo una vista presenta. Cerrar el buscador sin elegir vuelve al formulario como estaba.

**D5 · ¿Uno o dos guardados?** → Uno: el ingreso y su unión se guardan juntos. Con `enlazar`, que guarda por su cuenta, un fallo a medias dejaría el ingreso sin unir.

**D6 · ¿Qué pasa al quitar la unión con la X?** → En un ingreso nuevo queda sin categoría y hay que elegirla, como la maqueta. En uno ya guardado pasa a «Reembolsos», como en el resto de la app.

**D7 · ¿Cuándo se ofrece el botón?** → En un ingreso nuevo y al editar uno corriente. No en transferencias, ajustes, préstamos ni lo que viene de un grupo.

**D8 · ¿Se puede hacer recurrente o favorito?** → No se ofrece mientras es devolución: la unión es con un gasto concreto y no se repite.

**D9 · ¿Cómo se abre una devolución ya guardada?** → Como ingreso, con su gasto. Si el gasto aún no llegó por la nube, se abre como hoy y guardar conserva la unión.

**D10 · ¿Y en otra moneda?** → La vista previa usa la cuenta que hará el cálculo guardado, y cada número lleva «≈» con el umbral de toda la app (5 %), no por cualquier tasa inexacta.

**D11 · Duplicar una devolución** → La copia conserva el gasto, a la vista y con su vista previa. Nada se guarda hasta «Guardar».

**D12 · ¿Se toca `DevolucionesService.swift`, que no está en `toca:`?** → Sí, solo para unir sin guardar.
Por qué: con `enlazar` el ingreso y su unión iban en dos guardados, y un fallo entre ambos dejaba un ingreso suelto.

**D13 · ¿Vuelve el teclado tras elegir el gasto?** → No: tapaba la vista previa, que es lo que la persona tiene que leer.
