Yala
# Maquetas 2.4: conciliador de estados de cuenta (3 propuestas con variantes)
---
toca: docs/propuestas/conciliador-2-4/, tickets/backlog/2026-12-07-maquetas-conciliador-2-4.md, tickets/done/2026-12-07-maquetas-conciliador-2-4.md
esfuerzo: high
cierre: cierra-sola
card: tablero-conciliador-automatico-de-estados-de-cue-shgd
---

Pedido de Jürgen (7-dic, widget t2308s12690, 21:06 Lima): encolar las 8 sesiones de maquetas de los desarrollos grandes de 2.4. Esta es la sesión 5 de 8. **Es una sesión de diseño: no construye nada en la app.** No se toca código de Yala; solo documentos de propuesta, el ticket de implementación y las capturas del estado actual.

Cards del tablero que cubre (enlázalas al PR; ver «Cierre»):
- `tablero-conciliador-automatico-de-estados-de-cue-shgd` (lote P01)

## Qué hay que diseñar
Diseñar el flujo completo del conciliador: el usuario sube las fotos o el PDF del estado de cuenta de un mes para una cuenta, Yala lo compara registro por registro con lo que tiene (aunque el nombre cambie, por ejemplo «Supermercados Peruanos» frente a «Plaza Vea»), y le muestra los movimientos que faltan para registrarlos y cuadrar con el saldo del banco. Desde la entrada hasta el resultado: carga, comparación, coincidencias, faltantes, diferencias y cierre.

## Qué se entrega (entregable visual, no Markdown ni PDF)
Un artifact interactivo de Claude, usable en el iPhone de Jürgen y en el escritorio, con:
1. **El estado actual para comparar**, con capturas reales del simulador (Yala Dev, cuentas de staging) o del iPhone 14, incrustadas en el artifact para que funcione solo.
2. **Tres propuestas distintas** (A, B, C), cada una con **variantes** (por ejemplo A1, A2…). Todo se puede tocar: navegación entre pantallas, estados reales (vacío, con datos, error, sin Pro, claro y oscuro) y datos realistas de Perú en soles (S/), con nombres, comercios y montos creíbles. Ningún dato real de nadie.
3. **Cada pregunta abierta resuelta como variantes dentro de las propuestas**, para que Jürgen decida mirando y eligiendo, no leyendo:
   - **¿Dónde empieza el conciliador?** Variantes de entrada: desde Registros, desde la edición de la cuenta y desde la tarjeta de la cuenta en el Panel.
   - **¿Qué hace con las diferencias: crea todo solo o pregunta una por una?** Una propuesta por estilo: revisión por lotes con «Registrar todo lo que falta», revisión una por una, y un resumen primero con detalle al tocar.
   - **¿Es Pro? ¿Usa IA?** Variantes de qué parte usa IA (comparación de nombres) y dónde aparece el candado de Pro, con el estado sin Pro.
4. **Selector de elección** guardado en la base del artifact (colección `decisiones`, un documento por tema, con `opcion` y `nota`), como en las maquetas anteriores (ver `docs/propuestas/deudas-directas-con-personas/NOTA.md`).
5. **Cierre del artifact**: por propuesta, resumen corto de pros, contras y complejidad de construirla (S/M/L, qué archivos o sistemas toca), y la **recomendación de la sesión** con su razón.
6. Un **ticket de implementación listo para encolar** con el diseño recomendado, criterios de aceptación y pruebas previstas, en `tickets/backlog/2026-12-07-maquetas-conciliador-2-4.md` (pasa a `tickets/done/` al cerrar el diseño). Cada ticket nuevo lleva su card en el tablero, enlazada.

La fuente del artifact vive en `docs/propuestas/conciliador-2-4/` (`index.html` y las capturas que use). Nada de Markdown como entregable: si hace falta una nota, va dentro del artifact.

## Material que ya existe (reutilízalo, no lo rehagas)
- Idea de Jürgen (26-nov): ver el contexto de la card. Entrada posible: Registros, edición de cuenta o tarjeta de la cuenta («¿Tus datos no cuadran con la app del banco? Usa el conciliador automático»).
- En el repo: `docs/propuestas/2026-11-22-esto-lei/index.html`, `docs/maquetas/captura-cuenta-automatica-y-reglas/index.html`, `tickets/backlog/pdf-statement-pages-without-currency-pick-no-account.md`.
- Código para leer (no tocar): `Yala/App/Views/Import/`, `Yala/Services/ImportPreviewService.swift`, `Yala/App/Views/Accounts/`.
Los caminos con `~/Claude/entregas` viven en la Mini. Si corres en la Max, léelos con `ssh mini cat <ruta>`.

Privacidad: el estado de cuenta de ejemplo es 100 % inventado. No uses, copies ni pegues contenido real de estados de cuenta ni de correos del banco, ni en el artifact, ni en capturas, ni en el PR.



## Cómo trabajar
- Base: la rama `2.4`. Trabaja en un worktree propio desde `origin/2.4` y abre el PR contra `2.4`. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI. Commits y PR van sin firma de IA.
- Límite de simuladores: 2 en la Max, 1 en la Mini. Tienes permiso para un segundo simulador (donde el tope lo deje) o para el iPhone 14 de QA por DeviceMCP. Pipeline serial en la Mini: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender uno, capturar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar. Apaga los simuladores que abriste.
- Pruebas solo en Yala Dev con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques. El iPhone 14 tiene la cuenta de Google REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; cualquier dato de prueba se llama `PRUEBA-…`, se borra antes de cerrar y se lista en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Para capturar el estado actual basta mirar pantallas sin crear datos. El iPhone 18 Pro Max personal de Jürgen no se usa nunca. Si el iPhone 14 está ocupado, usa el simulador; no reintentes en bucle.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- PREGUNTAR, NO SALTAR: si algo vital te bloquea, pregunta o deja checkpoint según el modo; no lo saltes ni lo des por supuesto. Lo menor y reversible lo decides con la opción recomendada y lo anotas. Las preguntas de diseño no son vitales: van al artifact como variantes y Jürgen elige al revisar.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es. Nada de carpetas enteras fuera de `docs/propuestas/conciliador-2-4/`.

## Cierre
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario, con el link del artifact de las propuestas. Secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada».
- Las cards de arriba pasan a «in qa» a nombre de Jürgen, con un comentario con el link del artifact: él decide al revisar, porque hace falta su elección. No las pases a done.
- Termina con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Base 2.4 o 2.3.1?** → `origin/2.4`, PR contra `2.4`.
Por qué: la rama 2.4 existe otra vez (las maquetas hermanas de integraciones, avisos y Live Activities ya están mergeadas ahí); el `CLAUDE.md` que dice «2.4 se borró» está desfasado. Alternativa descartada: 2.3.1, que contradice el encargo y separa esta maqueta de sus hermanas.

**D2 · ¿Qué es cada propuesta?** → A = revisión por lotes (A1 todo marcado, A2 por tipo con destino por fila); B = una por una (B1 botones, B2 deslizar); C = resumen primero (C1 tarjetas, C2 calendario).
Por qué: es el eje que pide el encargo («crea todo o pregunta una por una o resumen primero»); las variantes resuelven una pregunta interna de cada estilo.

**D3 · Entrada, Pro e IA y destino como mandos transversales del probador**, no atados a una propuesta.
Por qué: son preguntas independientes del estilo de revisión; atarlas a A/B/C haría imposible elegir combinaciones. Se guardan como temas aparte en `decisiones` (`propuesta`, `entrada`, `pro`, `destino`).

**D4 · Variantes de Pro** → P1 todo Pro; P2 primera gratis y luego Pro; P3 gratis con Excel/CSV sin IA, Pro con PDF/fotos.
Por qué: hoy la foto ya es Pro con cupo de prueba (`ImageEntryFlowLogic.trialUsedUp`); leer PDF exige IA, emparejar por monto y fecha no.

**D5 · Recomendación** → A1 + hoja de la cuenta + P2 + registrar directo.
Por qué: A1 es la idea de Jürgen del 26-nov y reusa la lista de «Esto leí»; la hoja de la cuenta ya trae cuenta y saldo; P2 reusa el cupo de prueba existente.

**D6 · Capturas** → simulador iPhone 17 Pro con datos sembrados (`-uitest-seed realista`), no cuentas de staging ni iPhone 14.
Por qué: Device MCP estaba reflejando el iPhone 14 (posible uso por otra sesión) y el seed basta para ver pantallas sin crear datos. «Esto leí» se reusa de la captura del 22-nov.

**D7 · Artifact como página HTML con `publish_files`**, no el tipo Design.
Por qué: el encargo pide la fuente en `docs/propuestas/conciliador-2-4/index.html` y base `decisiones`, igual que las maquetas hermanas.
