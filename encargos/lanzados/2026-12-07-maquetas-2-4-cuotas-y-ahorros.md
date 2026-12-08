Yala
# Maquetas 2.4: cuotas y préstamos de banco, y ahorros con metas (3 propuestas con variantes por tema)
---
toca: docs/propuestas/cuotas-y-ahorros-2-4/, tickets/backlog/2026-12-07-maquetas-cuotas-y-ahorros-2-4.md, tickets/done/2026-12-07-maquetas-cuotas-y-ahorros-2-4.md
esfuerzo: high
cierre: cierra-sola
card: tablero-pagos-en-cuotas-registrar-una-compra-a-p-7jy1
---

Pedido de Jürgen (7-dic, widget t2308s12690, 21:06 Lima): encolar las 8 sesiones de maquetas de los desarrollos grandes de 2.4. Esta es la sesión 4 de 8. **Es una sesión de diseño: no construye nada en la app.** No se toca código de Yala; solo documentos de propuesta, el ticket de implementación y las capturas del estado actual.

Cards del tablero que cubre (enlázalas al PR; ver «Cierre»):
- `tablero-pagos-en-cuotas-registrar-una-compra-a-p-7jy1` (Cuotas, lote P04)
- `tablero-seguimiento-de-ahorros-con-metas-rhvi` (Ahorros con metas, lote P06; muévela a mano)

## Qué hay que diseñar
Dos temas en un solo artifact con una pestaña por tema, con el mismo lenguaje visual porque comparten pantallas (Planificación y Flujo de caja). (A) Cuotas: registrar un préstamo del banco o una compra a plazos, con o sin interés (TEA), ver lo que falta pagar, las próximas cuotas, y cómo salen en el Flujo de caja y en el aviso de pago de la tarjeta. (B) Ahorros con metas: crear metas con aportes y progreso, cuándo llegas según el Flujo de caja, y cuentas de ahorro y depósitos a plazo con interés ganado y proyectado.

## Qué se entrega (entregable visual, no Markdown ni PDF)
Un artifact interactivo de Claude, usable en el iPhone de Jürgen y en el escritorio, con:
1. **El estado actual para comparar**, con capturas reales del simulador (Yala Dev, cuentas de staging) o del iPhone 14, incrustadas en el artifact para que funcione solo.
2. **Tres propuestas distintas** (A, B, C), cada una con **variantes** (por ejemplo A1, A2…). Todo se puede tocar: navegación entre pantallas, estados reales (vacío, con datos, error, sin Pro, claro y oscuro) y datos realistas de Perú en soles (S/), con nombres, comercios y montos creíbles. Ningún dato real de nadie.
3. **Cada pregunta abierta resuelta como variantes dentro de las propuestas**, para que Jürgen decida mirando y eligiendo, no leyendo:
   - **Cuotas: ¿es un tipo de pago planificado, parte de deudas o algo propio?** Una propuesta por camino (como pago planificado especial, dentro de una sección de Deudas, o sección propia «Cuotas»), con el mismo préstamo de ejemplo.
   - **Cuotas: ¿cómo se tratan las cuotas de tarjeta con y sin interés, y se registra el interés como movimiento solo?** Variantes: con interés manual, con TEA y cuota calculada, y sin interés; con el interés registrado solo cada mes o solo proyectado.
   - **Ahorros: ¿la meta está atada a una cuenta real o es una alcancía virtual? ¿se comparte con un Grupo?** Variantes: meta atada a una cuenta, alcancía virtual, y meta compartida con un grupo (solo en el diseño; nada de esto se prueba con datos reales en Compartido).
   - **Ahorros: ¿el interés se registra como movimiento o solo se proyecta? ¿Es Pro?** Variantes de interés (movimiento automático / solo proyección) y de qué parte sería Pro, mostrando el candado donde corresponda.
4. **Selector de elección** guardado en la base del artifact (colección `decisiones`, un documento por tema, con `opcion` y `nota`), como en las maquetas anteriores (ver `docs/propuestas/deudas-directas-con-personas/NOTA.md`).
5. **Cierre del artifact**: por propuesta, resumen corto de pros, contras y complejidad de construirla (S/M/L, qué archivos o sistemas toca), y la **recomendación de la sesión** con su razón.
6. Un **ticket de implementación listo para encolar** con el diseño recomendado, criterios de aceptación y pruebas previstas, en `tickets/backlog/2026-12-07-maquetas-cuotas-y-ahorros-2-4.md` (pasa a `tickets/done/` al cerrar el diseño). Cada ticket nuevo lleva su card en el tablero, enlazada.

La fuente del artifact vive en `docs/propuestas/cuotas-y-ahorros-2-4/` (`index.html` y las capturas que use). Nada de Markdown como entregable: si hace falta una nota, va dentro del artifact.

## Material que ya existe (reutilízalo, no lo rehagas)
- Informe de competencia de préstamos (16-nov, Jürgen eligió la opción A: cuotas de banco aparte de préstamos con personas): https://claude.ai/artifact/QzRNwaoVQqWtFhixL3q7wy, fuente `docs/analisis/2026-11-16-competencia-prestamos-ia/`. Ejemplo de cálculo ya medido: préstamo de S/ 10 000 a TEA 18,5 % en 24 cuotas, cuota S/ 494,88.
- `~/Claude/entregas/Yala--propuestas-tarjeta-credito/` (fecha de corte y de pago de la tarjeta), `docs/diseno/calendario-pagos-planificados/`, `docs/maquetas/flujo-limites-pagos-y-moneda/index.html`, `docs/analisis/2026-11-17-flujo-de-caja-replanteo/artifact/index.html`.
- Tickets viejos de contexto: `tickets/backlog/debt-tracking.md`, `tickets/backlog/savings-tracking.md`.
- Código para leer (no tocar): `Yala/App/Views/Planning/`, `Yala/App/Views/Reports/CashFlow/`.
Los caminos con `~/Claude/entregas` viven en la Mini. Si corres en la Max, léelos con `ssh mini cat <ruta>`.


**Coherencia visual.** Los dos temas usan el mismo estilo de cards, barras de progreso y presencia en el Flujo de caja, para que se sientan una sola familia.


## Cómo trabajar
- Base: la rama `2.4`. Trabaja en un worktree propio desde `origin/2.4` y abre el PR contra `2.4`. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI. Commits y PR van sin firma de IA.
- Límite de simuladores: 2 en la Max, 1 en la Mini. Tienes permiso para un segundo simulador (donde el tope lo deje) o para el iPhone 14 de QA por DeviceMCP. Pipeline serial en la Mini: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender uno, capturar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar. Apaga los simuladores que abriste.
- Pruebas solo en Yala Dev con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques. El iPhone 14 tiene la cuenta de Google REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; cualquier dato de prueba se llama `PRUEBA-…`, se borra antes de cerrar y se lista en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Para capturar el estado actual basta mirar pantallas sin crear datos. El iPhone 18 Pro Max personal de Jürgen no se usa nunca. Si el iPhone 14 está ocupado, usa el simulador; no reintentes en bucle.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- PREGUNTAR, NO SALTAR: si algo vital te bloquea, pregunta o deja checkpoint según el modo; no lo saltes ni lo des por supuesto. Lo menor y reversible lo decides con la opción recomendada y lo anotas. Las preguntas de diseño no son vitales: van al artifact como variantes y Jürgen elige al revisar.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es. Nada de carpetas enteras fuera de `docs/propuestas/cuotas-y-ahorros-2-4/`.

## Cierre
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario, con el link del artifact de las propuestas. Secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada».
- Las cards de arriba pasan a «in qa» a nombre de Jürgen, con un comentario con el link del artifact: él decide al revisar, porque hace falta su elección. No las pases a done.
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass, modo nocturno)

1. **Base**: `origin/2.4` existe y la rama nace en su punta (medido; el CLAUDE.md dice que 2.4 se borró el 6-dic, pero se recreó y las maquetas hermanas mergearon ahí). PR contra `2.4`.
2. **Estructura del artifact**: dos pestañas (Cuotas, Ahorros). En cada una, A/B/C son **dónde vive** la función (cuotas: pago planificado especial / dentro de Deudas / pestaña propia; ahorros: pestaña «Metas» en Planificación / dentro de Tus cuentas / sección propia). Las variantes 1-2-3 son la pregunta de fondo (cuotas: sin interés / TEA calculada / interés manual; ahorros: atada a cuenta / alcancía / compartida con grupo). Las otras preguntas (registro del interés, qué es Pro) van como mandos del probador.
3. **Decisiones en la base**: colección `decisiones`, un documento por tema (`cuotas`, `ahorros`) con `opcion` (p. ej. «A2»), `nota` y los campos de las preguntas extra.
4. **Capturas del estado actual**: simulador con Yala Dev y la semilla de demo local (`-uitest-seed realista`), sin iniciar sesión en staging: Planificación y Flujo de caja son datos locales y así no hace falta ninguna cuenta. El iPhone 14 no se usa.
5. **Recomendación**: cuotas A2 (pago planificado con TEA y cuota calculada, interés solo proyectado, gratis); ahorros A1 (pestaña Metas, atada a una cuenta, interés solo proyectado con botón para registrar, 2 metas gratis).
6. **Ticket**: uno solo para los dos temas (el `toca:` nombra un fichero), en `tickets/backlog/` porque el diseño se cierra cuando Jürgen elija.
7. **Formato de montos**: el que muestra la app en es-PE (S/ 1,234.56), medido en las capturas.
