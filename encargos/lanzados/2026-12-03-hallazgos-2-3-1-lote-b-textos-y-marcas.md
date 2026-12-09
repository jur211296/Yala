Yala
# Alinear textos y marcas desfasados con «Solo gastos» y el plan gratis (lote B de hallazgos de 2.3.1)
---
toca: Yala/App/Views/Statistics/, Yala/App/Views/Panel/, Yala/App/Views/Import/, Yala/App/Views/Inbox/, YalaTests/HallazgosLoteBTextosMarcas/, capturas/2026-12-03-hallazgos-lote-b/, tickets/done/2026-12-03-hallazgos-lote-b-textos-marcas.md, tickets/backlog/2026-12-03-hallazgos-lote-b-textos-marcas.md
esfuerzo: medium
cierre: cierra-sola
---

## Contexto
Hallazgos aprobados por Jürgen el 3-dic para 2.3.1, todos de textos y marcas que quedaron desfasados:
1. (h-cca254c542) Con «Solo gastos», la ayuda del flujo de dinero sigue diciendo «por dónde entra (ingresos)».
2. (h-997f768373) Los otros widgets del Panel todavía escalan la barra contra los ingresos con «Solo gastos» (el de Flujo de caja ya se arregló; el de Tendencias que dice «Tus ingresos cubren el 457 %» está cubierto por otra sesión: confirma si ya entró).
3. (h-f0bc22e0f3) La hoja de la parte «Presupuestos» (desde Estadísticas › Observaciones) sigue diciendo «Tu presupuesto empieza a contar el mes que viene» en un caso donde ya no es cierto.
4. Faltan las marcas de aproximado «≈» en tres totales: Distribución (h-a6a1e08c98, h-6335ec648f), Top categorías y Tendencias.
5. La vista previa del import no lista una fila de saldo inicial que no entra en el plan gratis.
6. (h-15cdc498b4) Con siete registros, «Guardar 7 · S/ 248.71» se parte en dos líneas en el iPhone 17 Pro.

## Qué se pide
Confirma cada uno, arregla los que sigan pasando y fija cada texto nuevo en los 16 idiomas (`add-l10n-key.sh`; sin reordenar claves). Para el punto 6, mide en iPhone 17 Pro y SE con texto grande antes y después. Los textos nuevos respetan el tono de la app y es-419.

## Cómo trabajar (común)
- Versión **2.3.1**: base `origin/2.3.1`, PR contra `2.3.1`. NADA entra en `2.3` ni en `1.0`. El PR 1267 (onboarding viejo) no es parte de esto.
- Antes de tocar nada, confirma CADA hallazgo contra el código actual de `2.3.1` (algunos son de hace dos semanas y pueden estar resueltos por otra sesión: revisa commits, PR mergeados y cards done). Los que ya no pasen, no los toques: anótalos en el cierre como «ya resuelto» con la evidencia. Los hallazgos están en la bandeja: `python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos` (los ids van entre paréntesis).
- Cada punto que sí pase: ticket con su card (enlázala o créala con `tablero`; todo ticket nuevo lleva card), arreglo mínimo, y una prueba que fije el comportamiento. Lote de 4 a 6 arreglos en UN PR y UN cierre. Si un punto resulta grande o pide una decisión de producto o diseño, déjalo fuera con su card y dilo en el cierre; no lo adivines.
- Si un arreglo toca dinero, nube, migraciones, fechas o formularios, pasa por el revisor con checklist como en los demás encargos.
- Cualquier cambio visible: `capturas/antes.png` y `capturas/despues.png` en una subcarpeta propia del lote y lístalas en el cierre.
- Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala. Un solo DerivedData sin caché de compilación, borrado al cerrar. Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; apágalos al terminar. Ninguna espera de más de 3 min sin escribir avance.
- Toma el turno de merge con `turno_merge.py` antes de mergear/empujar al final.

## Cierre
Cierra sola con /cerrar-total cuando el PR esté mergeado en `2.3.1` (o explicado por qué no). Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»), la lista de hallazgos con su resultado (arreglado / ya resuelto / fuera con card) y el informe como Página.

## Paso 0 — decisiones (resueltas en semi, sin consultar: todas menores y reversibles)

Medido contra `origin/2.3.1` (eef0e3a71) antes de tocar nada:

1. **Base.** El worktree nació en `2.3`; se movió a `origin/2.3.1` con `reset --keep` antes del primer cambio.
2. **Qué hallazgo es cada punto.** El punto 4 mezclaba dos cosas: `h-a6a1e08c98` no es una «≈», es la marca
   «Escrito con tus datos de las…» del resumen con IA, que Distribución no enseña. Los tres «≈» que faltan son los de
   `h-e2ecc665ae` (total de «Distribución del flujo», total de «Top categorías» del Panel y KPI de ingresos/gastos de
   Tendencias). El punto 5 es `h-b24d2c6f5d`. Se arreglan todos los que siguen pasando.
3. **Ya resueltos, no se tocan:** el KPI «Tus ingresos cubren el 457 %» de Tendencias (entró con el lote B-C de Solo
   gastos), la tarta de Distribución con devoluciones (`h-6335ec648f`, ticket `pie-header-total-unmarked`, 23-nov) y
   «Guardar 7 · S/ 248.71» en dos líneas (`h-15cdc498b4`: el botón pasó a una línea que encoge el mismo 22-nov, después
   del hallazgo). La parte «con filtro de categoría» de `h-6335ec648f` es la familia `fx-category-totals-unmarked`
   (backlog, decisión ya tomada: lo elegido no se mide) y no entra.
4. **Punto 2 (widgets escalan contra ingresos).** El Panel ya escala bien; lo que sigue mal son las dos vistas previas
   del widget de Flujo de caja (hoja «?» y Configurar panel), que pasan `isExpensesOnlyMode: false`. Se les pasa el modo.
5. **Textos nuevos en tabla propia** (`HallazgosLoteB.strings`, 16 idiomas), como los lotes de Solo gastos, en vez de
   `add-l10n-key.sh`, que los apila al final de `Localizable.strings` (lo edita a la vez el PR de la Bandeja). La clave
   vieja `panel.health.budget.headline.startsNextMonth` se deja en el catálogo y se retira su acceso.
6. **Copy.** Ayuda del flujo con Solo gastos: «El recorrido de tu gasto del período: a dónde va, agrupado por tipo de
   necesidad…». Hoja de Presupuestos sin nota con presupuestos: «Ninguno de tus presupuestos cubre este período, así
   que esta parte no cuenta.» (el único caso que llega ahí, según `motivoSinNota`).
7. **«≈» con la regla de siempre** (`ApproximateMarkThreshold`, numerador = magnitudes dudosas, denominador = la cifra
   que se pinta). Top categorías reusa la marca de la tarta de categorías (mismas filas, misma cifra).
8. **Toca más allá del `toca:`**: `Yala/Utils/` (L10n), `Yala/Resources/` (tabla nueva), `Yala/App/Logic/`
   (`ImportPreviewLogic`, Sankey) y `Yala/Services/TrendDataProcessor.swift`. Ninguna otra sesión viva los toca.
