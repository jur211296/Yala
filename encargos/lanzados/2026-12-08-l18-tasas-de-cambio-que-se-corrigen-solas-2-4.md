Yala
# Lote L18 · Tasas de cambio que se corrigen solas (2.4)
---
toca: Yala/Services/CurrencyChangeService.swift, Yala/Services/ExchangeRateService.swift, Yala/Services/CurrencyConverter.swift, Yala/Utils/CurrencyUtils.swift, YalaWidgets/Services/WidgetDataService.swift, YalaTests/LoteL18Tasas/, YalaUITests/LoteL18Tasas/, capturas/2026-12-08-l18-tasas-de-cambio-2-4/, tickets/backlog/currency-change-asks-rates-for-the-old-currency.md, tickets/done/currency-change-asks-rates-for-the-old-currency.md, tickets/backlog/fx-widget-drops-missing-currency.md, tickets/done/fx-widget-drops-missing-currency.md, tickets/backlog/fx-unknown-currency-code-collapses-to-usd.md, tickets/done/fx-unknown-currency-code-collapses-to-usd.md, tickets/backlog/converted-amount-sweep-blind-to-input-changes.md, tickets/done/converted-amount-sweep-blind-to-input-changes.md, tickets/backlog/fx-repair-sweep-has-no-canary.md, tickets/done/fx-repair-sweep-has-no-canary.md, tickets/backlog/2026-12-08-lote-l18-tasas-de-cambio-2-4.md, tickets/done/2026-12-08-lote-l18-tasas-de-cambio-2-4.md
esfuerzo: high
cierre: cierra-sola
card: tablero-lote-l18-tasas-de-cambio-que-se-corrigen-mlmz
---

Lote L18 del roadmap de 2.4 (`docs/roadmap/2.4/README.md`, puesto 15): que los importes convertidos se corrijan solos cuando cambias de divisa preferida o llegan las tasas del día. Jürgen autorizó encolar lo que pueda ir (8-dic, 06:16 Lima). No toca Grupos.

## Qué se pide (una sección por card en el PR; un PR y un cierre para todo el lote)
1. `tablero-al-cambiar-de-divisa-preferida-la-app-pi-jeuh` · Al cambiar de divisa preferida, la app pide las tasas de la divisa que dejas y no de la nueva. Ticket `currency-change-asks-rates-for-the-old-currency`.
2. `tablero-estadisticas-y-el-widget-de-inicio-no-se-zrtr` · Estadísticas y el widget de inicio no se corrigen solos cuando llegan las tasas del día con la app abierta. Sin ticket: va en el ticket del lote.
3. `tablero-tres-caminos-guardan-tasas-sin-avisar-a-shqw` · Tres caminos guardan tasas sin avisar a la app, y la marca «≈» puede quedarse con la tasa buena ya guardada. Sin ticket: va en el ticket del lote.
4. `tablero-el-widget-de-tasas-deja-de-ensenar-tu-di-yvdy` · El widget de tasas deja de enseñar tu divisa, sin explicación, cuando la tasa del día no la trae. Ticket `fx-widget-drops-missing-currency`. Si arreglarlo pide un texto o un diseño nuevo en el widget, no lo inventes: deja de enseñar nada roto con lo que ya existe (por ejemplo, la última tasa conocida con su marca «≈») y deja la propuesta con opciones en el cierre.
5. `tablero-una-divisa-fuera-del-catalogo-se-trata-c-ozeo` · Una divisa fuera del catálogo se trata como dólares y se presenta como conversión exacta. Ticket `fx-unknown-currency-code-collapses-to-usd`.
6. `tablero-ningun-detector-caza-que-se-cambie-la-di-5a5k` · Ningún detector caza que se cambie la divisa, el importe o la fecha de un movimiento sin recalcular su conversión. Ticket `converted-amount-sweep-blind-to-input-changes`.
7. `tablero-el-barrido-que-corrige-tasas-1-1-antigua-pnkt` · El barrido que corrige tasas 1:1 antiguas no deja ningún dato de cuántas filas curó. Ticket `fx-repair-sweep-has-no-canary`. Si el canario necesita `MetricsService`, `BLOQUEANTE:` (lo toca otro lote de la cola).
- Ticket del lote: `tickets/backlog/2026-12-08-lote-l18-tasas-de-cambio-2-4.md` → done al cerrar, con las cards 2 y 3.
- Nada de esto puede borrar ni reescribir importes que la persona puso a mano: solo se recalculan las conversiones derivadas.
- Hecha cuando: las 7 cards tienen su prueba con mutante en `YalaTests/LoteL18Tasas/`, y si algo se ve (widget, Estadísticas), capturas antes y después en `capturas/2026-12-08-l18-tasas-de-cambio-2-4/`.
## Presupuesto de pruebas de interfaz
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.
## Reglas
- Antes de empezar: mira en `git log origin/2.4`, en los PR mergeados recientes y en las cards de done o in qa si algo de esto ya está hecho. Si lo está, no lo repitas: enlaza el PR en la card y anótalo en el cierre.
- Trabaja en un worktree propio desde `origin/2.4` (ver `ramas-base.conf`: Yala → 2.4) y abre el PR contra `2.4`. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI: no esperes el merge ni te quedes a arreglar el CI (si el PR queda en rojo, lo toma el destrabe nocturno). Toma el turno de merge con `turno_merge.py`. Commits y PR van sin firma de IA.
- Pipeline serial: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, probar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Simuladores: en la Mini, 1 como mucho; en la Max, hasta 2 (tienes permiso para un segundo simulador allí). Al cerrar, apaga y borra los simuladores que usaste.
- Tienes permiso para el iPhone 14 de QA por DeviceMCP (candado de flota: si está ocupado, sigue con el simulador). El iPhone 14 tiene la cuenta REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; los datos de prueba se llaman `PRUEBA-…`, se borran antes de cerrar y se listan en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Las pruebas para el simulador apuntan al simulador, nunca al iPhone 14 por error.
- El iPhone personal de Jürgen (iPhone 18 Pro Max) no se usa nunca.
- Pruebas en Yala Dev, solo con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- Textos: reutiliza los que ya existen. Si hace falta uno nuevo, `BLOQUEANTE:` con el texto propuesto (los `.strings` no están en el `toca:`).
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es.
- REGLA PREGUNTAR, NO SALTAR: no te saltes pasos ni inventes credenciales, permisos o decisiones de seguridad. Lo menor y reversible lo decides tú y lo anotas. Lo que sea diseño de UI o de producto sin decisión de Jürgen no se inventa: se deja como propuesta con opciones en el cierre.
- Pruebas nuevas en su propia subcarpeta (la del `toca:`), cada una comprobada con su mutante (quitar el arreglo la pone en rojo).
- Tickets por archivo: cada card de este lote cierra su ticket (backlog → done) en el mismo PR. Cada ticket nuevo que abras lleva su card en el tablero, enlazada.
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario y en español neutro latinoamericano (si hay cambio visible, con capturas antes y después lado a lado). Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.
- El cierre lleva las secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar» (y «Lección», si aplica).
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en semi; lo vital, a Jürgen)

1. **Base del PR: `2.4`, como dice el encargo.** El `CLAUDE.md` dice que `2.4` se borró el 6-dic, pero medido al
   cerrar (`git ls-remote`): `2.4` existe, la rama nace de su punta (`66218604e9`) y los lotes 2.4 del 7-8 dic
   (#1385–#1393) se mergean ahí; contra `2.3.1` el PR arrastraría 37 commits de 2.4. Al principio anoté `2.3.1` por
   fiarme del `CLAUDE.md`; corregido.
2. **Ampliación del `toca:`** — aprobada por Jürgen en el chat, por archivo y previo `turno_merge.py ver`:
   `DetailContainerView.swift` (card 2), `ExchangeRateWidget.swift`, `ExchangeRateWidgetModels.swift`,
   `ExchangeRateWidgetHelper.swift`, `PanelViewModel.swift` (card 4).
3. **Card 1** — `ensureRates(for:alsoNeeding:)`: el cambio de divisa pide también la de destino; inyección por
   `exchangeRateServiceOverride` para la prueba.
4. **Card 2** — Estadísticas oye `.yalaExchangeRatesUpdated` y recalcula. La reparación en `TransactionUpdateService`
   queda fuera del toca (parcial, se dice en el cierre).
5. **Card 3** — un solo aviso (`announceRatesPersisted`: post en el centro inyectado + refresco del widget), solo si se
   persistió alguna fila. `AccountCurrencyMigrationService` conserva su post duplicado (fuera del toca, se anota).
6. **Card 4** — decidido por Jürgen: la divisa que falta en la fila de hoy se arrastra de la última fila que la trae
   (30 filas como mucho) y se marca con «≈». Nunca 1:1 inventado. Sin texto nuevo: el glifo ya existe.
7. **Card 5** — una divisa fuera del catálogo nunca sale `.exact`: `outsideCatalogQuality` degrada la calidad en las
   tres rutas; los alias («S/») y la identidad no cambian. El AC de Grupos ya lo cubre `convertWithLatestRate`.
8. **Card 6** — mecanismo: source-scan por función con el receptor resuelto (declaración, `for … in`, nombre),
   exenciones con motivo e igualdad exacta, y los dos controles positivos del ticket. Los otros dos mecanismos tocan el
   canon de sync o todos los escritores: fuera del toca. El hallazgo de `ImportUndoService.performUndo` va a ticket
   nuevo con su card, no se arregla aquí (fuera del toca).
9. **Card 7** — necesita `MetricsService` (fuera del toca): BLOQUEANTE en «Necesita de ti»; su ticket se queda en backlog.
10. **ADR-082** (Grupos y notificaciones): no aplica a este lote; se dice en el cierre.
