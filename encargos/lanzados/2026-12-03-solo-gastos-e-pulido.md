Yala
# Pulir «Solo gastos»: sin signo menos, textos de pagos pausados, pesos de la salud y VoiceOver
---
toca: Yala/App/Views/Planning/ScheduledPaymentsListView.swift, Yala/App/Views/Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleView.swift, Yala/App/Logic/Calculators/FinancialScoreCalculator.swift, Yala/App/Views/Statistics/TrendsTabView.swift, YalaTests/SoloGastosPulido
esfuerzo: high
cierre: cierra-sola
---

## Contexto
Jürgen revisó la auditoría 2.4 del modo «Solo gastos» (2-dic) y aprobó TODOS los lotes con las opciones recomendadas. El informe con las causas, el archivo y la línea de cada hallazgo y las capturas está en el PR de la auditoría (rama `encargo/2026-12-02-auditoria-solo-gastos-2-4`): léelo con `git show origin/encargo/2026-12-02-auditoria-solo-gastos-2-4:docs/analisis/auditoria-solo-gastos-2-4/informe.md` (y las capturas en la misma carpeta de esa rama). El artifact visual está en https://claude.ai/artifact/8vER2ZoVYuDNU8rhESQ9Pe. Cuando una propuesta del informe tenga opciones, toma la marcada como recomendada; si no hay marca, la primera propuesta. Lo que el informe dice que es «inferido» (sin probar en pantalla), mídelo antes de cambiar nada.
Versión de trabajo: **2.3.1** (decisión de Jürgen, 2-dic: 2.3.1 sale primero y se integra en la rama `2.3.1`, creada desde el tag `v2.3`; al publicar se mergea a `2.4`). Parte de `origin/2.3.1` y abre el PR con destino `2.3.1`. NADA entra en `2.3` ni en `1.0` (Apple aún revisa 2.3). Antes de mergear, el PR debe pasar tests y coverage-index; si el ruleset de `2.3.1` todavía no existe (lo prepara el lote de ramas y CI), verifica tú esos dos checks a mano antes de mergear y no actives auto-merge sin ellos. Orden y criterio: `docs/roadmap/2.4/README.md` en `origin/2.4`.
Cards del lote: «Solo gastos · Lote E: pulido (signo menos, textos y pesos de la salud)».

## Qué se pide (Lote E del informe: K1, K2, C3 y K4)
1. Sin signo menos en los gastos con el modo: detalle de cuenta, filas y total del día de Registros, Bandeja y Pagos planificados (el widget de flujo ya lo quitó en 2.2; reutiliza esa lógica).
2. Pagos planificados: «Sin ingresos ni pagos pausados» pasa a «Sin pagos pausados».
3. Salud financiera: enseñar el peso renormalizado (hoy 32/28/20 suman 80 % y la nota real reparte 40/35/25).
4. VoiceOver del «?» de la tarjeta de Tendencias: «Tendencia de gastos».
5. Si otro lote ya tocó un archivo de la lista, rebasea antes de editar; con el modo desactivado nada cambia.

## Cómo trabajar
- Pruébate sola al máximo, como en /barrido-qa: simulador, tests y capturas antes y después (`capturas/2026-12-03-solo-gastos-e-pulido/antes.png` y `capturas/2026-12-03-solo-gastos-e-pulido/despues.png` en el worktree, y lista esas rutas en el cierre). Puedes usar un segundo simulador si hace falta o el iPhone 14 por Device MCP (con su candado; si está ocupado, sigue con otra cosa o el simulador). Solo pasa a «in qa» a nombre de Jürgen lo que sí o sí necesita un iPhone real, con un guion corto; lo demás va a done con evidencia.
- Presupuesto de pruebas de interfaz: corre solo las pruebas que toca el cambio y la suite completa una sola vez al final; si una falla 2 veces por timeout, anótala como inestable y sigue; tope de 30 min en pruebas de interfaz; ninguna espera de más de 3 min sin escribir avance; antes de compilar mira la carga de la máquina.
- Textos nuevos en español neutro latinoamericano, con todas las localizaciones que ya tenga la app.
- Cada cambio con su test que fije el comportamiento en el modo «Solo gastos» y que el modo normal no cambia.
- Las cards del lote ya existen: enlázalas y mueve su estado con `tablero`; cualquier ticket nuevo lleva su card. Sin firma de IA en commits ni PR.
- Los archivos `.ckdb` de CloudKit sin commitear de ~/Yala no se tocan.

## Cierre
Cierra sola con /cerrar-total cuando el trabajo esté completo. Si aparece una decisión vital, déjala como card «Espera decisión» a nombre de Jürgen según el modo de la sesión.

## Paso 0 — decisiones (resueltas en autónomo, bypass, modo nocturno)

- **Base y destino:** la rama nace de `origin/2.3.1` (`reset --keep`; el worktree nació en 2.3) y el PR va contra `2.3.1`, que ya tiene ruleset con `tests` y `coverage-index` (CLAUDE.md del 2-dic): auto-merge permitido.
- **Textos nuevos en tabla propia** (`SoloGastosPulido.strings`, 16 idiomas), como hizo el lote B/C: el PR de los lotes B y C (abierto) y el del lote D tocan `Localizable.strings`, `RecordsTabView` y `TrendsTabView`; así no chocan.
- **K1 (signo menos):** una regla, `SoloGastosPulidoLogic.shownAmount`: con el modo, un gasto (sin `balanceAdjustmentType` y no ingreso según `TransactionClassificationLogic`) se pinta sin signo; ingresos, transferencias y ajustes conservan el suyo. Se aplica en `RecordRowView` (Registros, búsqueda, detalle de categoría), `RecentRecordsWidget` (detalle de cuenta y Últimos registros del Panel: es la misma fila, y dejarla con signo en el Panel sería la incoherencia), total del día de Registros, `InboxDraftRowView` y `ScheduledPaymentRowView.amountText` (lista y línea de tiempo). El total del día del calendario de planificados ya era sin signo. **Ampliado (asumido):** también el detalle del registro (`TransactionDetailSheet`, lo que abre tocar la fila) y la hoja «pagado» de un planificado, porque tocar una fila sin signo abriría el mismo gasto con «-»; `OrphanedRecordsSheet` (mantenimiento) se deja y va a «Encontrado».
- **K2:** «Sin pagos pausados» solo con el modo; sin él, el texto de siempre.
- **C3:** con el modo, cada peso se enseña dividido entre la suma de las tres partes que cuentan (40 / 35 / 25), igual que `computeTotal`. Se aplica en las tres superficies que lo pintan: cabecera de sección, «¿Cómo se calcula?» y la frase de «sin presupuestos». Sin el modo, los pesos nominales. Si además falta una parte, no se re-reparte otra vez: esa fila ya dice «No cuenta» (igual que hoy sin el modo).
- **K4:** se resuelve en el propio botón (`WidgetInfoButton`, nombre según `WidgetInfoKind` y el modo): el «?» de la tendencia del Panel tiene el mismo nombre y el mismo fallo. `TrendsTabView` no hace falta tocarlo. Solo cambia el nombre para VoiceOver; el título de la hoja sigue igual (no lo pide el informe).
- **Pruebas:** tests unitarios de la lógica y del cableado en `YalaTests/SoloGastosPulido`; capturas antes/después en el simulador con la semilla `grupos` y `-uitest-expenses-only`. Nada pide iPhone real: va a done.
