Yala
# Lote del 28-dic: cifras, títulos, importación y campañas Pro
---
card: YAL-816
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
toca: Yala/App/Views/Statistics/DetailContainerView.swift, Yala/App/Views/Statistics/StatsHeroView.swift, Yala/App/DesignSystem/Movimiento/Movimiento.swift, Yala/App/Views/Reports/FinancialReportView.swift, Yala/App/Views/Reports/ReportComparisonViews.swift, Yala/Services/ImportFueraDelHilo.swift, Yala/Utils/TransactionCSVImportService.swift, Yala/Services/InitialBalanceService.swift, Yala/Utils/CategoryImportHelper.swift, Yala/App/Logic/AltaEnCuentaGrande/AltaDeMovimiento.swift, gateway/src/ofertasPro/campanas.ts, gateway/test/ofertas-pro.test.ts, YalaTests/LoteHallazgos28Dic/, YalaTests/MovimientoPanel/MovimientoPanelTests.swift, tickets/done/2026-12-28-lote-hallazgos-28-dic.md
---

## Contexto

Escrito el 2026-12-28. Jürgen aprobó el 28-dic (t2595u) corregir estos cuatro hallazgos. Trabaja sobre `origin/2.4`. Son independientes entre sí y de `mascota-burbuja-y-altura-libre`, con el que este encargo no comparte archivos. Notas de origen: `tickets/done/2026-12-27-animaciones-resorte-c-panel-y-periodo.md`, `tickets/done/2026-12-27-ciclo-dia-de-pago-presupuestos-avisos-informes.md` y `tickets/done/2026-12-27-lote-guardado-y-tipo-de-cambio.md`.

## Qué se pide

1. **Estadísticas y Resumen: la cifra grande rueda.** Hoy, si el último cálculo tardó más de 0,6 s, la cifra grande muestra el esqueleto y no rueda; en Resumen pasa siempre. Está en `RelevoDePeriodo` (`Yala/App/DesignSystem/Movimiento/Movimiento.swift`), `conservaLasCifras(en:)` de `Yala/App/Views/Statistics/DetailContainerView.swift` y `StatsHeroPendingLogic` de `Yala/App/Views/Statistics/StatsHeroView.swift`. Haz que la cifra grande ruede suavemente cuando corresponde en Estadísticas y en Resumen, aunque el cálculo tarde más de 0,6 s, conservando la identidad de la cifra. Deja el esqueleto solo cuando de verdad no hay un dato inicial. Evita que una cifra vieja quede presentada como definitiva bajo el período nuevo (el problema del barrido de la build 8). La franja de salud de Resumen (`ResumenOpcionBViews.swift`) usa la misma señal `statsHeroFiguresPending`: separa la señal de la cifra grande para que esa franja no muestre la nota anterior bajo el período nuevo. Con «Reducir movimiento», sin animación. Actualiza `YalaTests/MovimientoPanel/MovimientoPanelTests.swift`, que hoy fija el comportamiento anterior.

2. **Informes: títulos grandes con letra grande.** Los títulos grandes de Informes («Reportes financieros» y los encabezados de la pantalla) se cortan cuando el usuario aumenta el tamaño de letra; ya pasaba antes. Revísalo en Comparativa y en Flujo de caja con Dynamic Type grande y tamaños de accesibilidad, también en iPhone SE y en idiomas con textos largos. `Yala/App/Views/Reports/FinancialReportView.swift` pone el título de navegación y contiene `ReportChipsHeaderStack`, la cabecera común de las dos pestañas; `Yala/App/Views/Reports/ReportComparisonViews.swift` contiene el encabezado de la comparación. Haz que los títulos se lean completos, en varias líneas si hace falta, sin cambiar el aspecto con el tamaño normal y sin reintroducir el rebote del encabezado al hacer scroll (ver los comentarios de `ReportChipsHeaderStack`).

3. **Importación: dos casos residuales de escritura concurrente.** En el PR #1733 quedaron dos filas que la importación sigue escribiendo enteras, de modo que un cambio de otro dispositivo durante el guardado se pierde: (a) el saldo inicial al que el archivo adelanta la fecha y (b) la categoría que estrena subcategoría. Ver el comentario de `ownersChanged` en `Yala/Services/ImportFueraDelHilo.swift`, `TransactionCSVImportService` (retroceso de la fecha del saldo inicial), `InitialBalanceService.updateInitialBalanceDateIfNeeded` y `CategoryImportHelper.fetchOrCreateSubcategory`. Corrige ambos casos para que se conserve el cambio concurrente y la importación aplique lo suyo, apoyándote en `AltaDeMovimiento` si sirve. Mantén la importación todo o nada, el deshacer de la importación y la sincronización con iCloud y la nube. No cambies el esquema de datos. Conserva la firma pública de `CategoryImportHelper`.

4. **Campañas programadas de Yala Pro.** `campanasPublicadas` en `gateway/src/ofertasPro/campanas.ts` publica hoy en `/config` todas las campañas vigentes y programadas, aunque falten muchos días. Limítalo a las vigentes y a las que empiezan dentro de la ventana de caché de `/config`: publica cada campaña 24 horas antes del primer instante en que empieza en algún lugar del mundo (UTC+14, como en `haEmpezado`). `startsOn` es un día del calendario de cada persona. La caché HTTP de `/config` es de 300 s y la app relee `/config` como mínimo cada 6 h al abrirse (`RemoteFlagDecisionLogic.refreshMinInterval`), así que 24 h cubren ambas. La campaña sigue sin poder usarse antes de su fecha y las terminadas siguen sin publicarse. Actualiza los comentarios del propio archivo. Si no hace falta, no cambies `gateway/src/config.ts`.

5. **Pruebas.** Unitarias en `YalaTests/LoteHallazgos28Dic/` para los puntos 1 a 3: cifra grande con cálculo lento, con cálculo rápido, en Resumen, primera carga sin datos y «Reducir movimiento»; títulos de Informes con letra grande; importación con cambio concurrente durante el guardado en los dos casos, usando los ganchos de `ImportFueraDelHilo.Seams` como `YalaTests/LoteGuardadoYTipoDeCambio/CambioAjenoDuranteElGuardadoTests.swift`. En `gateway/test/ofertas-pro.test.ts`, prueba campañas vigentes, terminadas, justo en el límite de la ventana, fuera de ella y en los husos extremos.
   - Permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP (tope: 2 simuladores en la Max, 1 en la Mini). Compila una vez y corre las pruebas filtradas sin recompilar.
   - Deja capturas de antes y después de los cambios visibles en `capturas/`.

6. **Cierre y entrega.** Commits y PR sin firma de IA (el hook la rechaza). Deja la nota en `tickets/done/2026-12-28-lote-hallazgos-28-dic.md` y anota ahí, y en el cierre, que el cambio de campañas requiere despliegue de `gateway/` por Dan después del merge. No despliegues tú. Termina con `/cerrar-total` (cierre autónomo). Al cerrar, apaga y limpia los simuladores que usó esta sesión, y borra el DerivedData de su worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR ya se mergeó. No toques el DerivedData ni las cachés de otro worktree vivo.

## Qué NO hay que tocar

- Los cálculos de Estadísticas, Informes e importación, ni los períodos de «Mi mes».
- El resto de la importación ya corregido en el PR #1733, el esquema de datos y la creación manual de categorías.
- La firma de ofertas, las reglas de vigencia de las campañas y `PRO_OFFER_CAMPAIGNS` en `gateway/wrangler.toml`.
- La mascota y los archivos de `mascota-burbuja-y-altura-libre`, y la app web.

## Cómo se sabe que está bien

La cifra grande de Estadísticas y Resumen rueda al cambiar de período si ya había un dato; los títulos de Informes se leen completos con letra de accesibilidad; los dos casos de importación conservan los cambios de otro dispositivo; `/config` no publica campañas con más de 24 h de anticipación; las pruebas pasan.

---

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno). Se discuten en el PR.

- **La cifra de antes, mientras se calcula:** se queda atenuada (30 %) y VoiceOver no la lee. Así puede rodar sin pasar por la
  del período nuevo. Si el cálculo anterior fue corto (0,6 s), no se atenúa, como hoy.
- **Con «Reducir movimiento»:** atenuada y sin animación, en vez del esqueleto. El encargo deja el esqueleto solo para cuando no
  hay dato.
- **Título de Reportes:** el del sistema es de una línea. Si no cabe, lo pinta el contenido, dentro del scroll. Descartado:
  encogerlo (contradice la letra grande) y una barra propia arriba (es lo que rebotaba).
- **Saldo inicial al importar:** un guardado corto antes del grande, que se deshace si el grande falla. Descartado hacerlo
  después: un cierre en medio dejaría el archivo dentro y el saldo sin mover.
- **Fuera del `toca:`, a propósito:** una comprobación de `YalaTests/BugsBarridoBuild8/HeroBarridoBuild8Tests.swift` que fijaba
  el esqueleto en la cifra, dos líneas del contrato de campañas que decían lo contrario y tres reglas de `.claude/rules/`.
