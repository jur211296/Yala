Yala
# Maquetas 2.4: préstamos con personas sobre la pantalla de Personas (3 propuestas con variantes)
---
toca: docs/propuestas/prestamos-personas-2-4/, tickets/backlog/2026-12-07-maquetas-prestamos-personas-2-4.md, tickets/done/2026-12-07-maquetas-prestamos-personas-2-4.md
esfuerzo: medium
cierre: cierra-sola
card: tablero-seguimiento-de-deudas-personales-xjgs
---

Pedido de Jürgen (7-dic, widget t2308s12690, 21:06 Lima): encolar las 8 sesiones de maquetas de los desarrollos grandes de 2.4. Esta es la sesión 7 de 8. **Es una sesión de diseño: no construye nada en la app.** No se toca código de Yala; solo documentos de propuesta, el ticket de implementación y las capturas del estado actual.

Cards del tablero que cubre (enlázalas al PR; ver «Cierre»):
- `tablero-seguimiento-de-deudas-personales-xjgs` (Préstamos con personas, lote P05)

## Qué hay que diseñar
Diseñar «Préstamos con personas»: «Le presté S/ 500 a Diego», quién te debe y a quién debes fuera de los grupos, con abonos como pagos parciales y sin intereses de banco, construido sobre la pantalla de Personas que ya salió en 2.3.

## Qué se entrega (entregable visual, no Markdown ni PDF)
Un artifact interactivo de Claude, usable en el iPhone de Jürgen y en el escritorio, con:
1. **El estado actual para comparar**, con capturas reales del simulador (Yala Dev, cuentas de staging) o del iPhone 14, incrustadas en el artifact para que funcione solo.
2. **Tres propuestas distintas** (A, B, C), cada una con **variantes** (por ejemplo A1, A2…). Todo se puede tocar: navegación entre pantallas, estados reales (vacío, con datos, error, sin Pro, claro y oscuro) y datos realistas de Perú en soles (S/), con nombres, comercios y montos creíbles. Ningún dato real de nadie.
3. **Cada pregunta abierta resuelta como variantes dentro de las propuestas**, para que Jürgen decida mirando y eligiendo, no leyendo:
   - **¿Cómo se distingue un préstamo de un gasto compartido?** Variantes del alta: pantalla de persona con «Le presté / Me prestó» aparte del «Dividir», un selector de tipo al crear, y un solo alta que pregunta «¿es un préstamo o un gasto compartido?».
   - **¿Tiene fecha de vencimiento o recordatorio?** Variantes: sin fecha, con fecha opcional y con recordatorio suave (con el estilo de avisos de la sesión 1 si ya existe, o el actual).
   - **¿Cuenta en tu saldo y en el Flujo de caja?** Variantes: no cuenta (solo libro aparte), cuenta como cuenta por cobrar/pagar visible en el Flujo de caja, y cuenta solo al cobrarse. Muestra el efecto en el Panel.
4. **Selector de elección** guardado en la base del artifact (colección `decisiones`, un documento por tema, con `opcion` y `nota`), como en las maquetas anteriores (ver `docs/propuestas/deudas-directas-con-personas/NOTA.md`).
5. **Cierre del artifact**: por propuesta, resumen corto de pros, contras y complejidad de construirla (S/M/L, qué archivos o sistemas toca), y la **recomendación de la sesión** con su razón.
6. Un **ticket de implementación listo para encolar** con el diseño recomendado, criterios de aceptación y pruebas previstas, en `tickets/backlog/2026-12-07-maquetas-prestamos-personas-2-4.md` (pasa a `tickets/done/` al cerrar el diseño). Cada ticket nuevo lleva su card en el tablero, enlazada.

La fuente del artifact vive en `docs/propuestas/prestamos-personas-2-4/` (`index.html` y las capturas que use). Nada de Markdown como entregable: si hace falta una nota, va dentro del artifact.

## Material que ya existe (reutilízalo, no lo rehagas)
- Maquetas de deudas 1 a 1 de 2.3 (decididas): https://claude.ai/artifact/NfgWRf4y1eKSfaTkGkR1gf; en el repo `docs/propuestas/deudas-directas-con-personas/` (NOTA.md, index.html) y `docs/propuestas/compartido-grupos-personas-v2/`.
- Informe de competencia de préstamos (16-nov): https://claude.ai/artifact/QzRNwaoVQqWtFhixL3q7wy, fuente `docs/analisis/2026-11-16-competencia-prestamos-ia/` (estilo Vuelto: te debe / le debes / saldado).
- Ticket viejo: `tickets/backlog/debt-tracking.md`. Código para leer (no tocar): `Yala/App/Views/Compartido/`.
Los caminos con `~/Claude/entregas` viven en la Mini. Si corres en la Max, léelos con `ssh mini cat <ruta>`.

La pantalla de Personas pertenece a Compartido: las capturas del estado actual salen SOLO del simulador con Yala Dev y cuentas de staging. En el iPhone 14 no abras ni crees nada en Compartido ni en grupos.


**Coherencia visual.** Reutiliza la pantalla de Personas de 2.3; no la rediseñes, extiéndela.


## Cómo trabajar
- Base: la rama `2.4`. Trabaja en un worktree propio desde `origin/2.4` y abre el PR contra `2.4`. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI. Commits y PR van sin firma de IA.
- Límite de simuladores: 2 en la Max, 1 en la Mini. Tienes permiso para un segundo simulador (donde el tope lo deje) o para el iPhone 14 de QA por DeviceMCP. Pipeline serial en la Mini: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender uno, capturar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar. Apaga los simuladores que abriste.
- Pruebas solo en Yala Dev con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques. El iPhone 14 tiene la cuenta de Google REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; cualquier dato de prueba se llama `PRUEBA-…`, se borra antes de cerrar y se lista en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Para capturar el estado actual basta mirar pantallas sin crear datos. El iPhone 18 Pro Max personal de Jürgen no se usa nunca. Si el iPhone 14 está ocupado, usa el simulador; no reintentes en bucle.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- PREGUNTAR, NO SALTAR: si algo vital te bloquea, pregunta o deja checkpoint según el modo; no lo saltes ni lo des por supuesto. Lo menor y reversible lo decides con la opción recomendada y lo anotas. Las preguntas de diseño no son vitales: van al artifact como variantes y Jürgen elige al revisar.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es. Nada de carpetas enteras fuera de `docs/propuestas/prestamos-personas-2-4/`.

## Cierre
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario, con el link del artifact de las propuestas. Secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada».
- Las cards de arriba pasan a «in qa» a nombre de Jürgen, con un comentario con el link del artifact: él decide al revisar, porque hace falta su elección. No las pases a done.
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass)

1. **Base:** `origin/2.4` existe (el CLAUDE.md dice que se borró el 6-dic, pero volvió y las maquetas hermanas van ahí). Rama reapuntada a `origin/2.4`, PR contra `2.4`, como pide el encargo.
2. **Capturas:** las pruebas de captura ya existentes de Compartido (`CompartidoCapturasUITests`, `CompartidoDetallePersonaCapturasUITests`) en Yala Dev con semilla local de demo. No hace falta entrar con la cuenta de staging: Personas se ve con la semilla y no se crea nada en la nube ni en el iPhone 14.
3. **Propuestas:** A (en la ficha de la persona), B (pestaña «Préstamos» estilo Vuelto), C (tipo «Préstamo» en Nuevo registro). Variantes A1-A3, B1-B2, C1-C2; las tres preguntas abiertas, además, como mandos libres.
4. **Recomendación:** A1 + fecha opcional con recordatorio suave + «por cobrar» (reusa la cuenta del sistema Grupos y su interruptor) + gratis. Motivo: un número por persona y reuso del grupo de dos oculto (M frente a L).
5. **Ticket:** `tickets/backlog/2026-12-07-maquetas-prestamos-personas-2-4.md` con la recomendación; la card es la existente (`…-xjgs`), no se crea otra. El ticket se queda en `backlog` (es el de implementación, listo para encolar, como hicieron las sesiones hermanas); pasarlo a `done` lo sacaría de la cola. La card pasa a «in qa» a nombre de Jürgen.
6. **Pro:** se añade un tema de decisión `pro` (gratis / límite / solo Pro) porque el estado «sin Pro» lo pide; recomendado gratis.
