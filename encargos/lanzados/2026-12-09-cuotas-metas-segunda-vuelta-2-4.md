Yala
# Maquetas 2.ª vuelta: Planificados, Cuotas y Metas en Planificación
---
toca: docs/propuestas/cuotas-metas-2-4-segunda-vuelta/index.html, docs/propuestas/cuotas-metas-2-4-segunda-vuelta/img/, tickets/backlog/2026-12-07-maquetas-cuotas-y-ahorros-2-4.md, encargos/lanzados/2026-12-09-cuotas-metas-segunda-vuelta-2-4.md
esfuerzo: high
cierre: cierra-sola
card: tablero-pagos-en-cuotas-registrar-una-compra-a-p-7jy1
---

**Es una sesión de diseño: no construye nada en la app.** No se toca código de producto (`Yala/`, `YalaTests/`, `YalaUITests/`, servidor). Solo la fuente del artifact, sus capturas y la actualización del ticket de implementación que ya existe.

Cards: `tablero-pagos-en-cuotas-registrar-una-compra-a-p-7jy1` (Cuotas, P04) y `tablero-seguimiento-de-ahorros-con-metas-rhvi` (Metas, P06). Enlaza el PR en las dos.

## De dónde sale
La primera vuelta (PR #1384 y #1385, artifact https://claude.ai/artifact/JuJaweDsosp1wch3PkeREf, fuente `docs/propuestas/cuotas-y-ahorros-2-4/index.html`, ticket `tickets/backlog/2026-12-07-maquetas-cuotas-y-ahorros-2-4.md`) recomendó **cuotas A2** (la cuota como un pago planificado que sabe cuántas faltan, con TEA y calendario) y **ahorros A1** (chip «Metas», cada meta mira el saldo de **una** cuenta; bolsillo con Agregar, Retirar y Usar; tasa de ahorro; depósitos con TREA). Léelos primero y reutiliza lo que sirva (estilo, capturas de `img/`, cálculo del préstamo S/ 10,000 a TEA 18.5 % en 24 cuotas = S/ 494.88).

Jürgen respondió el 9-dic (16:05 Lima, decisión registrada como t2327u), textual:
> «Creo que cada uno debe ser un chip más en planificación. "Pagos planificados" pasa a llamarse "Planificados" para ocupar menos espacio y añadimos "Cuotas" y "Metas". En cuotas, me lo imagino para poder registrar pagos en cuotas, por ejemplo me compro hoy un celular a 1000 soles en 10 cuotas sin intereses, a nivel TC es una sola transacción de 1000, pero cada mes me va a llegar 100 en mi línea por pagar, y así. No serían pagos planificados que registrar cada mes. Lo otro es cosas tipo préstamos, creo que eso sí podría ir dentro de planificados, como una sección para ver cómo voy pagando, cuánto es mes a mes, cuántas cuotas faltan, etc, eso si genera un pago planificado mensual. Son cosas distintas. Consideremos todos los escenarios posibles. Después de eso, lo recomendado está bien pero creo que necesitamos una segunda vuelta de esto. En metas, me imagino atar a una o varias cubetas, entonces cada vez que entra dinero ahí se llenan las metas, poder destinar qué monto va a qué meta, basado en el acumulado total y un análisis de cuánto se va metiendo mes a mes, proyecciones, flujo de caja, etc.»

Lo que esto fija (no lo reabras):
- Planificación pasa de 2 chips (Presupuestos, Pagos planificados; `PlanningTab` en `Yala/App/Views/Planning/PlanningView.swift`) a 4: **Presupuestos · Planificados · Cuotas · Metas**.
- **Cuotas = compras en cuotas con tarjeta de crédito.** En la tarjeta es una sola compra (S/ 1,000), pero cada mes suma su cuota (S/ 100) a lo que toca pagar de la tarjeta. **No crea pagos planificados.**
- **Préstamos van dentro de Planificados**, como una sección con su avance (cuánto pagas al mes, cuántas cuotas faltan, cuánto debes). **Sí crean un pago planificado mensual.**
- **Metas se atan a una o varias «cubetas»**; el dinero que entra las va llenando; se reparte qué monto va a cada meta; hay análisis del ritmo mensual, proyecciones y flujo de caja.

## Qué leer del código (solo leer, para que las pantallas sean fieles a hoy)
- `Yala/App/Views/Planning/` (PlanningView, ScheduledPayments*, AsistentePagoPlanificado/).
- Tarjeta de crédito y lo que toca pagar: `Yala/App/Logic/CreditCardStatementLogic.swift`, `CreditCardStatementSummary.swift`, `Yala/App/Views/Panel/Sheets/CreditCardStatementBlock.swift`, `Yala/App/Views/Panel/Sheets/HojaCuentaTarjeta/`, `Yala/Services/CreditCardReminderScheduler.swift`.
- Flujo de caja: `Yala/App/Views/Reports/CashFlow/`. Ocurrencias de planificados: `Yala/App/Logic/Calculators/PlannedOccurrenceBuilder.swift`. Bandeja que casa con planificados: `Yala/App/Logic/BandejaPlanificadoMatchLogic.swift`.
- **«Cubeta» no existe hoy en el código ni en el glosario.** Averigua a qué puede referirse (cuentas, apartados/bolsillos de la 1.ª vuelta, algo de `docs/propuestas/cuentas-2-4/` o `presupuestos-ia-2-4/`) y presenta las interpretaciones como opciones A/B para que Jürgen confirme qué es una cubeta. No asumas una sola.
- Préstamos con personas ya tiene su propia maqueta: `docs/propuestas/prestamos-personas-2-4/` (ticket `tickets/backlog/2026-12-07-maquetas-prestamos-personas-2-4.md`, artifact https://claude.ai/artifact/5j37Q8VbiNqQRNsnKhBz3P) y `docs/propuestas/deudas-directas-con-personas/`. No lo rediseñes: muestra cómo se relaciona con Planificados › Préstamos y con Cuotas (dónde vive cada cosa y por qué no se mezclan con Grupos).

## Qué se pide
### 1. Mapa de todos los escenarios, con su tratamiento
Una pantalla del artifact con cada escenario, en qué chip vive, qué ve la persona, cómo cuenta en la tarjeta, en Planificados, en el Panel, en el mes financiero y en el Flujo de caja. Como mínimo:
- **Cuotas de tarjeta:** sin intereses (el celular de S/ 1,000 en 10 cuotas); con intereses (TEA/TCEA del banco); cuotas de distinto monto (la última distinta por redondeo o por el banco); pagar por adelantado o cancelar toda la deuda; devolución o anulación a mitad de las cuotas; compra que llega importada desde el estado de cuenta o un correo y ya trae «cuota 3/10» (empezar a mitad, no duplicar); cuotas en varias tarjetas a la vez; cambio de fecha de corte o de pago de la tarjeta; compra en moneda extranjera (dólares); cuotas diferidas (primera cuota meses después), si aplica.
- **Préstamos (en Planificados):** personal de banco, vehicular, hipotecario; con tasa; con seguro de desgravamen y comisiones dentro de la cuota; prepago parcial (reducir cuota o reducir plazo); refinanciación; préstamo que ya iba empezado al registrarlo; cuota pagada tarde o saltada.
- **Préstamo entre personas:** dónde va (maqueta aparte) y cómo se distingue de los préstamos de banco.
- **Metas:** una meta con una cubeta; una meta con varias cubetas; una cubeta para varias metas; reparto del dinero que entra por monto fijo o por porcentaje (y qué pasa con lo que sobra); meta sin fecha; meta con fecha («te faltan S/ X al mes»); meta cumplida; retirar dinero de una meta o usarlo (bolsillo de la 1.ª vuelta); proyección según el ritmo de los últimos meses; flujo de caja (cuándo llegas); qué pasa si baja el saldo de la cubeta por un gasto que no es de la meta.
- **Cruces:** cómo afecta todo al Panel (saldo, lo que falta pagar) y al mes financiero; cómo se ve cuando una misma compra o préstamo toca dos chips.
Agrega los escenarios que falten y márcalos como «agregado por la sesión».

### 2. Cómo se ve cada chip y cómo se cruzan
iPhones navegables con: el selector de 4 chips (¿caben «Presupuestos · Planificados · Cuotas · Metas» en un iPhone chico y con texto grande?); **Planificados** con su sección de préstamos; **Cuotas** (lista por tarjeta, detalle con el calendario, «cuota 4 de 10», cuánto queda); **Metas** (lista, detalle, reparto del dinero entrante, proyección). Y las pantallas donde se cruzan: la cuota de tarjeta suma a lo que toca pagar de la tarjeta cada mes **sin crear planificados**; el préstamo **sí** crea su planificado mensual; las metas en el Flujo de caja. Estados: vacío, con datos, sin Pro, claro y oscuro. Datos ficticios de Perú en soles (S/), creíbles; ningún dato real.

### 3. Decisiones abiertas como opciones, no decididas
La sesión **no decide la UI por Jürgen**. Para cada decisión abierta (por ejemplo: qué es una cubeta; cómo se registra una compra en cuotas: desde el movimiento de la tarjeta o desde el chip; dónde vive la sección de préstamos dentro de Planificados; reparto por monto o por porcentaje; qué es Pro), presenta opciones A/B (C si aplica) dentro del iPhone, con pros, contras, costo de construir (S/M/L) y la recomendación de la sesión. Un selector guarda la elección en la base del artifact (colección `decisiones`, como en la 1.ª vuelta).

### 4. Entregable
- **Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.** Maquetas interactivas con pantallas de iPhone, en lenguaje de usuario, sin jerga y en español neutro latinoamericano. Fuente en `docs/propuestas/cuotas-metas-2-4-segunda-vuelta/index.html` (capturas en `img/`). Debe funcionar en el iPhone de Jürgen y en escritorio.
- Dentro del artifact, arriba: **un resumen corto de qué tiene que decidir Jürgen** (lista de las decisiones con la recomendación de cada una).
- Actualiza `tickets/backlog/2026-12-07-maquetas-cuotas-y-ahorros-2-4.md`: marca que hay segunda vuelta, enlaza el artifact nuevo y deja claro que espera la elección de Jürgen. No reescribas la implementación hasta que él elija.
- Capturas reales de la app: opcionales. Puedes usar las de la 1.ª vuelta (`docs/propuestas/cuotas-y-ahorros-2-4/img/`, cópialas a tu carpeta si las usas). Si quieres capturas nuevas, tienes permiso para **un** simulador (Yala Dev, solo cuenta de staging `test@yala-app.pe`; no pidas ni busques su contraseña). **El iPhone 14 queda fuera de esta sesión.** El iPhone personal de Jürgen no se usa nunca. Si usas simulador: pipeline serial (build con `xcodebuild -jobs 2` sin simulador encendido, luego un simulador, luego apagarlo); al lanzar y al cerrar borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar; al cerrar apaga y borra el simulador.

## Qué NO hay que tocar
- Código de producto, servidor, migraciones, CloudKit, Supabase, Worker: nada. Ningún despliegue (eso es de Dan).
- La maqueta de la 1.ª vuelta (`docs/propuestas/cuotas-y-ahorros-2-4/`) y la de préstamos con personas: solo leer.
- Nada en Compartido ni en grupos con datos reales.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es.

## Reglas
- Antes de empezar, mira en `git log origin/2.4` y en los PR recientes si alguien ya hizo esta segunda vuelta; si es así, no la repitas y anótalo.
- Worktree propio desde `origin/2.4`; PR contra `2.4`. Rebasa una sola vez sobre `origin/2.4` justo antes de abrir el PR; nunca esperes el CI ni el merge de otro PR. Al terminar, deja el PR en auto-merge y cierra sin esperar el CI (si queda en rojo, lo toma el destrabe nocturno). Toma el turno de merge con `turno_merge.py`. Commits y PR sin firma de IA.
- Nadie va a contestar preguntas durante la sesión: ante una duda menor, elige lo recomendado, sigue y anótalo en «Decidido sin consultar». Lo que sea decisión de UI o de producto se deja como opción A/B en el artifact, no se decide.
- El cierre enlaza el artifact y lleva las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección». Al cerrar, las dos cards pasan a «in qa» asignadas a jurgen, con el link del artifact y la lista de decisiones.
- Termina con /cerrar-total.
