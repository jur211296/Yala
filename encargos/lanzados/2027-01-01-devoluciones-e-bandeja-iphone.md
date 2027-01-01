# Marcar devoluciones al revisar ingresos de la Bandeja en el iPhone
---
card: YAL-926
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
depende: Yala/devoluciones-e-ingreso-iphone
toca: Yala/App/Views/Inbox/InboxDraftEditSheet.swift, Yala/Services/DraftService.swift, Yala/Models/InboxDraft.swift, Yala/App/Views/Transactions/SubcategorySelectorSheet.swift, Yala/App/Views/Records/Devoluciones/TarjetaDevolucionView.swift, Yala/Services/DevolucionesService.swift, YalaTests/DevolucionesEBandeja/, Yala/Utils/L10n+DevolucionesEBandejaIphone.swift, tickets/backlog/2026-12-30-devoluciones-e-bandeja-iphone.md, tickets/done/2026-12-30-devoluciones-e-bandeja-iphone.md
---

## Contexto

Encargo escrito el 2026-12-30. Trabajo para la versión 2.4; la base es `origin/2.4` y el PR va a `2.4`. Esta es la sesión 9 de 15. Duración prevista: unas 2 horas.

Jürgen pagó S/ 100 con tarjeta, solo S/ 15 eran suyos y le yapean S/ 85. Esos S/ 85 no cuentan como ingreso y la categoría cuenta S/ 15. El 30-dic a las 10:29 (Lima) dictó la propuesta E, y a las 11:07 (Lima) la eligió (decisión 01MB3VAPQRR8BBCAAPNGYE0TAQ). A, B y C se descartan.

Lo decidido, que no se vuelve a abrir:
- No hay detección automática de yapes. El registro del gasto queda intacto, sin ningún menú debajo.
- Al crear un ingreso, a mano o desde la Bandeja, y al revisar un ingreso, debajo de las subcategorías de ingreso aparece un botón grande y destacado: «Devolución de un gasto registrado».
- El botón abre un buscador completo, con filtros flexibles para encontrar cualquier registro de hoy o de hace meses.
- Al elegir el gasto, el ingreso queda con la subcategoría especial «Devolución de gasto», el nombre recomendado por la sesión de propuestas.
- El gasto muestra «Mi parte»: el total, lo devuelto y lo que te queda. Categorías, presupuestos, Estadísticas y Panel cuentan solo «Mi parte».
- La web tiene paridad completa.

Lee primero el ticket `tickets/backlog/implementar-devoluciones-de-gasto.md` (reglas 1 a 13 de la E) y `.claude/rules/ingreso-gasto.md`. El ticket original tenía 10 piezas pensadas para A y después se amplió con la E; siguen solo las reglas de la E.

La sesión anterior es `devoluciones-e-ingreso-iphone` («Marcar un ingreso del iPhone como devolución de un gasto»). Lee su PR y su card para ver el contrato y las decisiones que dejó.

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

1. Pieza 7. Al revisar un ingreso de la Bandeja, muestra debajo de las subcategorías de ingreso el mismo botón grande y destacado «Devolución de un gasto registrado», el mismo buscador completo y la misma tarjeta del gasto elegido.
2. Al aprobar, guarda el registro real como devolución enlazada, en la cuenta donde llegó. Conserva la elección si la persona cierra y vuelve a abrir el ingreso antes de aprobar, con el mecanismo de borrador más simple. Si necesitas persistir un campo sincronizado nuevo, usa primero lo que ya permita guardar el borrador; si es imprescindible otro campo de nube, sepáralo y consulta antes de agregar SQL.
3. La Bandeja no pregunta ni detecta si un yape es una devolución. Aprobar varios a la vez no une nada.
4. También aplica al volver a abrir o revisar un ingreso de la Bandeja.

## Reglas comunes

- Textos en los 16 idiomas, en un archivo nuevo y propio `Yala/Resources/<idioma>.lproj/DevolucionesEBandejaIphone.strings` y su acceso `Yala/Utils/L10n+DevolucionesEBandejaIphone.swift`, con el patrón de `Cuotas24.strings`. Si el cambio necesita un fragmento de cobertura, agrégalo en `qa/coverage/devoluciones-de-gasto/`.
- Las pruebas nuevas van en `YalaTests/DevolucionesEBandeja/`.
- Al cerrar, deja la nota de esta pieza en `tickets/done/2026-12-30-devoluciones-e-bandeja-iphone.md` con `status: done` y su resolución. Si creaste antes `tickets/backlog/2026-12-30-devoluciones-e-bandeja-iphone.md`, muévelo.
- Simuladores: puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, mira `xcrun simctl list devices booted`. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador. Al terminar, apaga y limpia solo lo que tú encendiste.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Todo texto para personas va en español neutro latinoamericano.
- Esta sesión no debería necesitar SQL ni cambios en el gateway. Si aun así toca el gateway o SQL de Supabase, anótalo en «Despliegue» del PR y en el cierre: el despliegue o el SQL se le pasa a Dan después del merge.
- Si cambia qué datos se mandan a una IA, actualiza la política de privacidad (componente `Web/src/components/PrivacyPage.astro` y `Web/src/i18n/translations.ts`) en todos sus idiomas y anótalo en el PR. La web y la política salen a producción con la 2.4.

## Qué NO hay que tocar

- No implementes A, B ni C. Nada de detección automática de yapes, preguntas de la Bandeja ni menú nuevo debajo del gasto.
- No cambies cómo se calculan los saldos de las cuentas ni el comportamiento de los gastos de grupo.
- No despliegues nada, no apliques SQL en ningún entorno y no modifiques datos reales. No toques tickets ni archivos de otras sesiones.
- Las reglas que reciben avisos del banco, `InboxBulkActionsSheet.swift` y la detección de duplicados.

## Cómo se sabe que está bien

Un ingreso de la Bandeja se aprueba como devolución de un gasto elegido y cuenta igual que uno manual; un ingreso de la Bandeja sin tocar el botón se aprueba como ingreso normal. Aprobar varios no crea uniones. Pruebas y capturas.

Compila y ejecuta las pruebas relacionadas y la suite que corresponda antes del PR.

## Ramas y cierre

Trabaja sobre la rama base `origin/2.4`. No esperes el CI ni el merge de otros PR. Justo antes de abrir tu PR, haz `git fetch origin` y un solo rebase sobre `origin/2.4`; después compila o prueba una vez.
Si al arrancar `origin/2.4` todavía no tiene el cambio de la sesión anterior de esta cadena, que necesitas para construir, incorpora a tu rama una sola vez los commits de `origin/encargo/devoluciones-e-ingreso-iphone`, sin esperar. Explica en el PR de cuál continúa. En el rebase final, parte de `origin/2.4` conservando solo lo que falte.
Commits y PR sin firma de IA: nada de `Co-Authored-By`, «Generated with» ni menciones a Claude u otra IA. Pon `Part of YAL-926` en el cuerpo del PR.
Deja un solo PR en auto-merge y termina con `/cerrar-total` cuando el trabajo esté completo, según el modo de la sesión. Si una decisión vital lo impide, sigue las reglas de cierre de tu modo. Marca con `BLOQUEANTE:` solo lo que impida seguir.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR. Ninguna es vital.

**D1 · ¿Dónde se guarda el gasto elegido antes de aprobar?** → En este iPhone, apuntado con la clave del borrador, como la cuenta de enfrente de una transferencia (`BandejaTransferenciaMarca`).
Por qué: no pide campo de CloudKit, columna ni SQL. Alternativa descartada: `InboxDraft.targetTransactionID`, que no viaja a la nube de Yala y que los borradores de grupo leen como «ya tiene registro».

**D2 · ¿Qué pasa en otro dispositivo?** → El ingreso llega sin categoría y la pide. Nunca entra solo como ingreso normal.
Por qué: con el gasto elegido, el borrador se guarda sin subcategoría. Alternativa descartada: guardar la del gasto, que en otro teléfono lo aprobaría como ingreso de «Restaurantes».

**D3 · ¿Y deslizar, «Guardar los listos» y la tarjeta de Live Activity?** → Un ingreso con gasto elegido no se guarda de un toque: deslizar no se ofrece y el lote lo deja pendiente. Se aprueba abierto.
Por qué: «aprobar varios no une nada», y guardarlo sin unir perdería la elección sin avisar. Mismo trato que un borrador con grupo guardado.

**D4 · ¿Qué dice la fila mientras tanto?** → «Devolución de gasto • Cena con amigos» en vez de «Falta: Subcategoría», que sería falso. Son dos ficheros fuera del `toca:` (`InboxDraftRowView`, `InboxDraftSourceName`), con unas líneas cada uno.

**D5 · ¿A qué ingresos se ofrece?** → A cualquier ingreso de la Bandeja que no venga de un grupo.
Por qué: `DevolucionesService` no admite lo de grupos, y el encargo no deja cambiar su comportamiento.

**D6 · Cambiar a gasto o transferencia** → Suelta el gasto elegido. Elegir una subcategoría también. Como en Nuevo registro.

**D7 · La memoria de comercios** → No aprende nada de una devolución, y la sugerencia en vivo no pisa el gasto elegido.
Por qué: un yape de Ana no es «Restaurantes».

**D8 · Reabrir uno aprobado cuyo registro se borró** → Vuelve con su gasto elegido si sigue existiendo; si no, pide categoría.

**D9 · Recurrente** → «Guardar y hacer recurrente» no sale con un gasto elegido: una devolución es de un gasto concreto.

**D10 · Si el gasto se borró o dejó de valer al aprobar** → No se guarda nada y sale el mismo aviso que en Nuevo registro.

**D11 · «Apuntarlo ahora» sobre un ingreso con gasto elegido** → También lo une.
Por qué: reusa el borrador de la Bandeja y, si no, la elección se perdía sin avisar. Lo encontró el revisor. El desvío está en `DraftService.approveDraft`, así que cubre cualquier otro camino.
