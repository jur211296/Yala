Yala
# Auditoría de widgets de WidgetKit: cuáles quitar, fusionar y mejorar (solo propuesta, con artifact visual)
escrito: 2026-12-21
cierre: propuesta-visual
esfuerzo: high
card: YAL-680
toca: docs/auditorias/2026-12-21-widgets-widgetkit, capturas/2026-12-21-auditoria-widgets-widgetkit
release: no

## Contexto
Jürgen, 21-dic-2026 (t2516u): «Los widgets de iOS kit creo que deberíamos auditarlos, tenemos demasiados y ni sabemos si todos son útiles, reduciría y los mejoraría». Dio luz verde para encolar todo lo que fue pasando (t2517u). Card YAL-680.
Es SOLO auditoría y propuesta: no se borra ni se cambia ningún widget hasta que Jürgen apruebe el recorte.
Rama base: 2.4. No esperar CI ni merge de ningún otro PR.

Inventario en origin/2.4 («YalaWidgets/YalaWidgetsBundle.swift»):
- Pantalla de inicio: Balance, Expense, CashFlow, TopCategories, TopSubcategories, CategoriesPie, SubcategoriesPie, LatestRecords, ScheduledPayments, Budgets, Groups, MonthSummary (extragrande: iPad y iPhone con iOS 27).
- Pantalla bloqueada: AccessoryBalance, AccessoryExpense, AccessoryBudget, AccessoryNextPayment.
- Accesos rápidos: QuickManualEntry, QuickVoiceEntry, QuickImageEntry.
- Controles: NewRecordControl, VoiceEntryControl, ImageEntryControl.
- Live Activities: TarjetaApplePay, TarjetaBancoCorreo, TarjetaPago, TarjetaPresupuesto, TarjetaVoz.

## Qué hay que hacer
1. Inventariar cada widget, control y Live Activity: qué muestra, tamaños, desde cuándo existe y qué lo diferencia de los demás.
2. Buscar datos de uso reales si existen (métricas, eventos, registros del repo o docs); si no hay, decirlo y clasificar por utilidad esperada, sin inventar cifras.
3. Clasificar: mantener, mejorar, fusionar o quitar, con el motivo de cada uno.
4. Proponer cómo mejorar los que queden, con referencias de **Mobbin** (widgets de apps de finanzas), citando app, pantalla y qué se toma. Si Mobbin pide iniciar sesión, avisa para recibir referencias desde el conector de Mobbin.
5. Capturas de los widgets actuales en simulador en «capturas/2026-12-21-auditoria-widgets-widgetkit/».
6. Entregar el informe en «docs/auditorias/2026-12-21-widgets-widgetkit/» y un **artifact visual de Claude** con el inventario, la clasificación y la propuesta, para que Jürgen elija.

## Reglas de compilación, simuladores y limpieza
- Permiso explícito para hasta **2 simuladores en la Max o 1 en la Mini**, o el **iPhone 14 de QA por DeviceMCP** (sin reintentar en bucle si sale ocupado).
- Al lanzar y al cerrar, borrar sin preguntar el DerivedData de este worktree y las cachés de XcodeBuildMCP de worktrees retirados/mergeados; apagar y limpiar los simuladores abiertos por esta sesión.

## Qué NO hay que tocar
- No borrar, fusionar ni modificar widgets ni código de YalaWidgets/, Yala/, gateway/, webapp/ ni Web/.
- No tocar los archivos de los lotes de la build 7.

## Cómo se sabe que está bien
- Informe y artifact visual con inventario completo, clasificación, propuesta de recorte y mejoras; enlace al artifact en el PR.
- Ningún cambio de código. Commits y PR sin firma de IA.
- Abrir PR hacia 2.4 y dejarlo en auto-merge apenas queda abierto con el CI en marcha (sin esperar CI ni merge).
- Terminar con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Qué cuenta como pieza?** → Las 27 registradas: 15 de inicio, 4 de bloqueo, 3 controles y 5 tarjetas en vivo.
Por qué: el encargo las nombra todas. Descartado: solo inicio, porque los de bloqueo repiten a los de inicio.

**D2 · ¿Con qué datos de uso se clasifica?** → Con la telemetría propia, en solo lectura, y se dice que no alcanza; se clasifica por utilidad esperada.
Por qué: cuenta toques, no cuál widget. Descartado: deducir un ranking.

**D3 · ¿Se publican las cifras de uso?** → No exactas: «menos de 3 aparatos».
Por qué: el repo es público, y el panel usa ese mismo corte.

**D4 · ¿Mobbin sin sesión?** → Páginas públicas y guías oficiales; petición al conector enviada, sin esperarla.
Por qué: iniciar sesión no le toca a la sesión, y es de noche. Descartado: parar.

**D5 · ¿Cómo saber qué pasa con un widget ya puesto al retirarlo?** → Probarlo con una app mínima fuera del repo.
Por qué: cambia cómo se hace el recorte y no se pueden tocar los widgets de Yala. Descartado: suponerlo por la documentación.

**D6 · ¿Se crean cards de construcción?** → No; salen cuando Jürgen elija.
Por qué: dependen del recorte.
