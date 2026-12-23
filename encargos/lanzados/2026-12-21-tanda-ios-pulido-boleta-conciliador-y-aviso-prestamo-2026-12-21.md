Yala
# iOS 2.4: pulido de Boleta y Conciliador en tarjeta + tipo de aviso propio para préstamos con personas
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: high
card: YAL-667
pruebas-pesadas: si
toca: Yala/App/Views/DividirBoleta/DividirBoletaLineaSheet.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorListoView.swift, Yala/App/Logic/Avisos24/TipoAviso24.swift, Yala/App/Logic/Avisos24/Avisos24Siembra.swift, Yala/App/Views/Inbox/Avisos24/Avisos24Apariencia.swift, Yala/Services/Groups/GroupSettlementReminderService.swift, Yala/App/Views/Settings/NotificationsSettingsView.swift, YalaTests/PulidoBoletaConciliadorAviso20261221, tickets/backlog/person-loan-reminder-needs-its-own-notice-type.md, tickets/done/person-loan-reminder-needs-its-own-notice-type.md, capturas/2026-12-21-tanda-ios-pulido-boleta-conciliador
release: no

## Contexto
Lote nocturno de 2.4 con tres tareas chicas de iOS completamente disjuntas de las demás sesiones en curso/cola:
1. **YAL-667 — Boleta: tres detalles de la hoja de la línea** (barrido build 7, PR #1637).
2. **YAL-617 — Conciliador en tarjeta: el cierre dice «Saldo en Yala: S/ -584.90» con signo menos** (barrido build 6, PR #1572).
3. **YAL-127 — El recordatorio de un préstamo con persona necesita su propio tipo de aviso** (ticket tickets/backlog/person-loan-reminder-needs-its-own-notice-type.md).

Si ajustas micro-UI (jerarquía visual, tipografía con texto grande o acciones en hoja/Bandeja), usa **Mobbin** como referencia de diseño iOS limpio y consistente con Yala.

Rama base: 2.4. No esperar CI ni merge de ningún otro PR.

## Qué hay que hacer
1. **YAL-667 (DividirBoletaLineaSheet.swift):**
   - En Porciones, corregir footerText para que no trunque el céntimo (ej. S/ 48.00 entre 7 debe redondear correctamente en vez de decir S/ 6.85 cuando cada porción es 6.86).
   - En inglés, quitar el espacio problemático en «100 %» (o usar espacio no separable / «100%») para que con texto grande el «%» nunca caiga solo a la línea siguiente.
   - Con texto grande, alinear a la izquierda el botón «Repartir lo que falta entre los vacíos» cuando pasa a dos líneas, igual que el resto de los controles de la hoja.
2. **YAL-617 (ConciliadorListoView.swift):**
   - En ConciliadorListoView.bloqueLinea, cuando la cuenta conciliada es una tarjeta de crédito, expresar la deuda en positivo y en lenguaje coherente con el resto de la pantalla («Tu deuda en Yala: S/ 584.90» en lugar de «Saldo en Yala: S/ -584.90»), manteniendo intacto el comportamiento para cuentas normales.
3. **YAL-127 (TipoAviso24.swift, Avisos24Siembra.swift, Avisos24Apariencia.swift, GroupSettlementReminderService.swift, NotificationsSettingsView.swift):**
   - Leer tickets/backlog/person-loan-reminder-needs-its-own-notice-type.md.
   - Dar al recordatorio de préstamo con persona su propio caso en TipoAviso24 para que tenga su interruptor propio en Ajustes › Avisos y no comparta .grupoTePagaron de Grupos.
   - Ajustar su enlace profundo (deepLink) para abrir la ficha de la persona en vez de la lista general de Compartido.
   - Mover el ticket a tickets/done/person-loan-reminder-needs-its-own-notice-type.md si queda cubierto por completo (o documentar en el PR si alguna acción secundaria de la maqueta queda fuera de alcance).
4. **Pruebas y capturas:**
   - Añadir pruebas unitarias en la subcarpeta nueva YalaTests/PulidoBoletaConciliadorAviso20261221/ cubriendo los tres arreglos.
   - Si aplica por el cambio visual de Boleta y Conciliador, dejar capturas antes/después en capturas/2026-12-21-tanda-ios-pulido-boleta-conciliador/.

## Reglas de compilación, simuladores y limpieza
- Permiso explícito para hasta **2 simuladores en la Max o 1 en la Mini**, o el **iPhone 14 de QA por DeviceMCP** (si el iPhone 14 sale ocupado, no reintentar en bucle: seguir en simulador).
- Compilar una sola vez (build-for-testing / xcodebuild -jobs 2 sin simulador booteado en Mini) y correr pruebas filtradas sin recompilar (test-without-building).
- Al lanzar y al cerrar, borrar sin preguntar el DerivedData propio de este worktree y las cachés de XcodeBuildMCP de worktrees ya retirados/mergeados; apagar y limpiar los simuladores que esta sesión abrió.

## Qué NO hay que tocar
- No tocar archivos de flujo de caja (MonthEndBalanceLogic, CashFlow*), DraftSourceType, InsightsCalculator, DraftService, gateway/ ni webapp/.

## Cómo se sabe que está bien
- Pruebas unitarias nuevas y afectadas en verde, con verificación de que fallan al revertir cada arreglo.
- Commits y PR sin firma de IA.
- Abrir PR hacia 2.4 y dejarlo en auto-merge apenas queda abierto con el CI en marcha (sin esperar CI ni merge).
- Terminar con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí, uno solo con las tres cards.
Por qué: son arreglos cortos y ninguna sesión viva toca esos ficheros. Alternativa descartada: partir el aviso en otro PR; duplicaba compilación y gate.

**D2 · ¿Cómo se redondea «por porción»?** → Al céntimo más cercano (48.00 entre 7 → 6.86), solo en el pie.
Por qué: es una cifra informativa; el reparto real sigue en `lineParts`. Alternativa descartada: tocar el reparto, que ya cuadra.

**D3 · ¿Cómo se escribe el porcentaje?** → Con el formato de iOS para el idioma de la app: «100%» en inglés, «100 %» con espacio que no se parte en español.
Por qué: el «%» nunca cae solo a otra línea. Alternativa descartada: quitar el espacio en todos los idiomas. La imagen compartida no se toca.

**D4 · ¿Dónde se dice la deuda en positivo?** → En el bloque de cada moneda, en la tarjeta de una sola moneda y en la variante con Bandeja. Con saldo a favor o a cero sigue «Saldo en Yala».
Por qué: las tres frases tenían el mismo signo menos. Alternativa descartada: solo `bloqueLinea`, que dejaba igual a las tarjetas de una moneda.

**D5 · ¿Qué nivel lleva el aviso de préstamo?** → El mismo de hoy: «Para saber», no suena, va a Bandeja › Avisos. Tipo `prestamoPersona`, interruptor `prestamos`, encendido de fábrica.
Por qué: el encargo pide separarlo, no cambiar cuándo molesta. Las ventas en cuotas siguen con el tipo de Grupos: no son del encargo.

**D6 · ¿Dónde va su interruptor?** → En una sección propia sin título, debajo de «Suenan», y su detalle dice «sin sonar». También en «Solo grupos».
Por qué: bajo «Suenan» sería falso, y «En la Bandeja» se oculta en «Solo grupos» y su pie habla de cambiar la hora.

**D7 · ¿Qué hace apagarlo?** → Retira lo programado y no lo apunta en la Bandeja; encenderlo lo vuelve a programar.
Por qué: es un aviso que no suena; si siguiera en la Bandeja, apagarlo no haría nada visible. El interruptor general conserva su trato: la Bandeja lo sigue guardando.

**D8 · ¿Qué enlace abre la ficha?** → `compartido/<id de la persona>`, con el molde de los avisos de pago y de tarjeta (`AlertDeepLink`). El `compartido` a secas de los avisos ya programados abre la pestaña Compartido.
Por qué: hoy ese enlace no lo reconoce nadie y tocar el aviso no abre nada. Alternativa descartada: `groups/<id>`, que abre la pantalla de grupo y cambiaría otros caminos.

**D9 · ¿Ficheros fuera del `toca:`?** → Los que el interruptor, el enlace y los textos necesitan (ajustes, enlace de avisos, navegación de Compartido, 16 idiomas y las pruebas que enumeran los tipos).
Por qué: sin ellos no hay interruptor ni enlace. Ninguna sesión viva ni PR abierto los declara.

**D10 · ¿Y las acciones de la maqueta?** → «Mandarle recordatorio» y «Mover fecha» desde la Bandeja quedan fuera: el encargo no las pide.
