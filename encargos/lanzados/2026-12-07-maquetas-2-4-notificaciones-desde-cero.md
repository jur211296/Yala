Yala
# Maquetas 2.4: notificaciones desde cero (3 propuestas con variantes)
---
toca: docs/propuestas/notificaciones-2-4/, tickets/backlog/2026-12-07-maquetas-notificaciones-2-4.md, tickets/done/2026-12-07-maquetas-notificaciones-2-4.md
esfuerzo: high
cierre: cierra-sola
card: tablero-lote-l14-notificaciones-desde-cero-7mi0
---

Pedido de Jürgen (7-dic, widget t2308s12690, 21:06 Lima): encolar las 8 sesiones de maquetas de los desarrollos grandes de 2.4. Esta es la sesión 1 de 8. **Es una sesión de diseño: no construye nada en la app.** No se toca código de Yala; solo documentos de propuesta, el ticket de implementación y las capturas del estado actual.

Cards del tablero que cubre (enlázalas al PR; ver «Cierre»):
- `tablero-lote-l14-notificaciones-desde-cero-7mi0` (paraguas, lote L14)
- `tablero-redisenar-las-notificaciones-desde-cero-b4jc`
- `tablero-aprobar-pago-automatizado-desde-la-notif-3ejh`
- `tablero-2-2-notificaciones-dentro-de-la-bandeja-yl22`
- `tablero-el-recordatorio-de-deuda-dice-lleva-sema-lzss`

## Qué hay que diseñar
Rediseñar las notificaciones de Yala desde cero: cómo se ven, qué avisos existen, cuándo salen, qué se puede hacer desde la propia notificación (aprobar un pago automático eligiendo cuenta y subcategoría) y cómo se ven los avisos dentro de la Bandeja. El recordatorio de deuda que dice «lleva semanas sin moverse» tras registrar un pago con fecha atrasada también entra como estado a diseñar.

## Qué se entrega (entregable visual, no Markdown ni PDF)
Un artifact interactivo de Claude, usable en el iPhone de Jürgen y en el escritorio, con:
1. **El estado actual para comparar**, con capturas reales del simulador (Yala Dev, cuentas de staging) o del iPhone 14, incrustadas en el artifact para que funcione solo.
2. **Tres propuestas distintas** (A, B, C), cada una con **variantes** (por ejemplo A1, A2…). Todo se puede tocar: navegación entre pantallas, estados reales (vacío, con datos, error, sin Pro, claro y oscuro) y datos realistas de Perú en soles (S/), con nombres, comercios y montos creíbles. Ningún dato real de nadie.
3. **Cada pregunta abierta resuelta como variantes dentro de las propuestas**, para que Jürgen decida mirando y eligiendo, no leyendo:
   - **¿Qué avisos existen y cuáles desaparecen?** Una propuesta con el inventario completo agrupado por importancia; otra con menos avisos (solo lo que pide una acción); otra con avisos resumidos en uno diario. Cada variante muestra qué avisos se quitan o se juntan.
   - **¿Cuántos son demasiados? ¿Horas de silencio?** Variantes de frecuencia (todo al momento, resumen diario, solo lo importante al momento) y de horas de silencio (sin silencio, silencio nocturno por defecto, el usuario elige), con la pantalla de Ajustes de cada una.
   - **¿Qué se puede hacer desde la notificación sin abrir Yala?** Variantes de acciones: ninguna (solo abre), botones fijos (Aprobar / Más tarde), y aprobar eligiendo cuenta y subcategoría (la card lo pide). Muestra qué cabe de verdad en una notificación del sistema y qué obliga a abrir Yala.
   - **¿Cómo se ve la lista de avisos dentro de la Bandeja?** Variantes: sección fija arriba, pestaña aparte y mezclados por fecha con el resto. Incluye los estados vacío, con avisos sin leer y con un aviso de deuda atrasada.
4. **Selector de elección** guardado en la base del artifact (colección `decisiones`, un documento por tema, con `opcion` y `nota`), como en las maquetas anteriores (ver `docs/propuestas/deudas-directas-con-personas/NOTA.md`).
5. **Cierre del artifact**: por propuesta, resumen corto de pros, contras y complejidad de construirla (S/M/L, qué archivos o sistemas toca), y la **recomendación de la sesión** con su razón.
6. Un **ticket de implementación listo para encolar** con el diseño recomendado, criterios de aceptación y pruebas previstas, en `tickets/backlog/2026-12-07-maquetas-notificaciones-2-4.md` (pasa a `tickets/done/` al cerrar el diseño). Cada ticket nuevo lleva su card en el tablero, enlazada.

La fuente del artifact vive en `docs/propuestas/notificaciones-2-4/` (`index.html` y las capturas que use). Nada de Markdown como entregable: si hace falta una nota, va dentro del artifact.

## Material que ya existe (reutilízalo, no lo rehagas)
- `docs/entry-points.md`, sección «Orden: qué sale primero», y `docs/notificaciones/GRUPOS-AUDITORIA-2-2.md` y `docs/apple-filtrado-notificaciones/README.md` (en el repo).
- `~/Claude/entregas/Yala--notificaciones-orden-prioridades/inventario-y-regla-de-avisos.md`: inventario de avisos y la regla de prioridad ya vigente.
- `~/Claude/entregas/Yala--notificaciones-grupos-revision/`, `~/Claude/entregas/Yala--notificaciones-abrir-destino-correcto/` y `~/Claude/entregas/2026-11-29-notificacion-sin-duplicar/`: lo ya decidido sobre destinos y duplicados.
- Código para leer (no tocar): `Yala/Services/NotificationService.swift`, `ReportNotificationService.swift`, `ScheduledPaymentNotificationService.swift`, `Yala/App/Views/Notifications/`, `Yala/App/Views/Inbox/`.
Los caminos con `~/Claude/entregas` viven en la Mini. Si corres en la Max, léelos con `ssh mini cat <ruta>`.


**Coherencia visual.** Esta sesión FIJA el lenguaje visual de avisos de 2.4 (tarjetas, íconos, tono, botones, colores por importancia, claro y oscuro). Déjalo como una sección propia y reconocible en el artifact y en `docs/propuestas/notificaciones-2-4/` para que las sesiones de Live Activities (2) y Presupuestos con IA (6) lo reutilicen.


## Cómo trabajar
- Base: la rama `2.4`. Trabaja en un worktree propio desde `origin/2.4` y abre el PR contra `2.4`. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI. Commits y PR van sin firma de IA.
- Límite de simuladores: 2 en la Max, 1 en la Mini. Tienes permiso para un segundo simulador (donde el tope lo deje) o para el iPhone 14 de QA por DeviceMCP. Pipeline serial en la Mini: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender uno, capturar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar. Apaga los simuladores que abriste.
- Pruebas solo en Yala Dev con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques. El iPhone 14 tiene la cuenta de Google REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; cualquier dato de prueba se llama `PRUEBA-…`, se borra antes de cerrar y se lista en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Para capturar el estado actual basta mirar pantallas sin crear datos. El iPhone 18 Pro Max personal de Jürgen no se usa nunca. Si el iPhone 14 está ocupado, usa el simulador; no reintentes en bucle.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- PREGUNTAR, NO SALTAR: si algo vital te bloquea, pregunta o deja checkpoint según el modo; no lo saltes ni lo des por supuesto. Lo menor y reversible lo decides con la opción recomendada y lo anotas. Las preguntas de diseño no son vitales: van al artifact como variantes y Jürgen elige al revisar.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es. Nada de carpetas enteras fuera de `docs/propuestas/notificaciones-2-4/`.

## Cierre
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario, con el link del artifact de las propuestas. Secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada».
- Las cards de arriba pasan a «in qa» a nombre de Jürgen, con un comentario con el link del artifact: él decide al revisar, porque hace falta su elección. No las pases a done.
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo (bypass), sesión nocturna 7-dic)

1. **Base**: `origin/2.4` existe (recreada el 7-dic, igual a `2.3.1`; ruleset con tests, coverage-index y gateway), aunque el `CLAUDE.md` diga que se borró el 6-dic. Se sigue el encargo: PR contra `2.4`.
2. **Formato del artifact**: página propia publicada desde ficheros (HTML + capturas), como las maquetas anteriores, y no el tipo «Design» de la cuenta: el encargo pide la base `decisiones` y estados tocables, y un artifact de tipo no deja cambiar su página.
3. **Estructura de las propuestas**: la primera pregunta (qué avisos existen) define las tres propuestas (A todo por importancia, B solo lo que pide una acción, C resumen diario). La frecuencia sale de la propuesta y de sus variantes (A todo al momento, B lo importante al momento, C1 resumen + importante, C2 solo resumen). Silencio, acciones y Bandeja son selectores dentro de cada propuesta, con dos variantes nombradas por propuesta (A1, A2, B1, B2, C1, C2).
4. **Estados**: con avisos, deuda atrasada, vacío, error (iOS con avisos apagados / fallo al aprobar) y sin Pro; claro y oscuro global.
5. **Decisiones en la base**: colección `decisiones`, un documento por tema (`propuesta`, `avisos`, `frecuencia`, `silencio`, `acciones`, `bandeja`), cada uno con `opcion`, `nota`, `cuando`. Reglas por defecto (escribe quien puede editar).
6. **Capturas del estado actual**: simulador (Mini, un solo simulador), Yala Dev con semilla de prueba; no se toca el iPhone 14 (no hace falta: basta mirar pantallas).
7. **Recomendación**: B1, construida en dos lotes (M sin la vista ampliada; L con ella).
8. **Ticket**: `tickets/backlog/2026-12-07-maquetas-notificaciones-2-4.md` con el diseño recomendado. Se queda en backlog porque el diseño no está cerrado hasta que Jürgen elija; pasa a `done/` cuando elija. Card nueva en backlog, versión 2.4, enlazada.
9. **Lenguaje visual**: sección `#lenguaje` del artifact + `NOTA.md` en la carpeta con los tokens, para Live Activities (sesión 2) y Presupuestos con IA (sesión 6).
