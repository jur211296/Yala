Yala
# Detalles de conciliación y Bandeja: cuotas guardadas desde la web, seis detalles de textos y pantalla chica, último segundo del día y lectura real de un PDF
---
card: YAL-747
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-24
pruebas-ui: si
toca: webapp/src/worker/escrituraBandeja.ts, webapp/src/client/app/Bandeja.tsx, webapp/src/client/app/BandejaDetalle.tsx, Yala/App/Views/Inbox/InboxDraftRowView.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorResultadoView.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorAjustesView.swift, Yala/App/Logic/Conciliador/ConciliadorTexto.swift, Yala/Resources/es.lproj/Localizable.strings, Yala/Resources/pt-BR.lproj/MascotaDentroDeGrupo.strings, Yala/App/Models/SharedModels.swift, YalaTests/DetallesConciliacionBandeja24/, webapp/test/detalles-conciliacion-bandeja-24/, tickets/backlog/last-second-of-the-day-falls-out-of-every-period.md, tickets/done/detalles-conciliacion-y-bandeja.md
---

Escrito: 2026-12-24. Jürgen pidió ese día, después de todo lo de 2.4, «un barrido y una subida nueva a TestFlight que asegure que tiene todo 2.4» (t2572u), y al preguntarle qué entra antes eligió «Sumar los 3 lotes de la mañana»: «Lanza también los 3 lotes de la mañana (grupos y saldo, detalles de conciliación y Bandeja, y revisión nocturna y CI) antes del barrido y TestFlight» (t2572s13927). Esta es la segunda de las cinco sesiones: el lote de detalles de conciliación y Bandeja. No depende del lote de grupos y saldo de tarjeta (tocan archivos distintos), así que puede correr a la vez en la otra máquina. Después vienen el barrido de 2.4 y el cierre con la nueva subida a TestFlight, que esperan a que cierren los tres lotes.

## Contexto

Hallazgos de cierres del 23 y 24-dic, en la bandeja de hallazgos de Frank (`~/Claude/flota/hallazgos/frank.jsonl` en la Max). El `toca:` nombra las zonas probables; confirma en el código dónde vive cada caso y, si está en otro archivo concreto, tócalo y dilo en el cierre (nunca carpetas enteras).

## Qué hay que hacer

1. **Compra en cuotas guardada desde Yala web** (`h-a46131802b`, card relacionada YAL-759; `h-bc2f842956`): la conciliación del iPhone manda a la Bandeja una compra con sus cuotas; si se aprueba desde Yala web, entra como un gasto de una sola vez (en el iPhone entra bien). Que Yala web lea las cuotas del borrador al guardarlo. Además, la fila de la Bandeja no dice que la compra va en cuotas (se ve solo al abrirla): que la fila lo avise, en el iPhone y, si aplica, en la web. Pruebas de la web en `webapp/test/detalles-conciliacion-bandeja-24/`.
2. **Los seis detalles de textos y pantalla chica de YAL-747** (barrido final de 2.4, `h-36ab226a44`; capturas en `~/Claude/entregas/2026-12-23-barrido-final-2-4/evidencia` en la Max):
   1. Resultado de la conciliación: con uno solo dice «1 coinciden» (`conciliador.result.summary`, 16 idiomas).
   2. Con nada marcado, el botón apagado dice «Registrar 1» (`ConciliadorResultadoView`, `max(marcadasTodas, 1)`).
   3. En tarjeta, el título del ciclo se corta en el iPhone SE: «21 de nov – 20 d…», y con XXL en portugués «21 de…».
   4. Con XXL en el SE, el panel de abajo con el aviso de categorías ocupa más de un tercio de la pantalla y deja poca lista a la vista.
   5. «Empieza con tu último mes»: el paso ya hecho sigue diciendo «Leyendo 3 páginas» con su ✓.
   6. En pt-BR y pt, la mascota de un grupo dice «Gastos anotados» y la pantalla dice «Despesas».
3. **Un gasto apuntado en el último segundo del día** (`h-4bc2c917da`, `tickets/backlog/last-second-of-the-day-falls-out-of-every-period.md`): un gasto apuntado entre las 23:59:59.0 y la medianoche no sale en Registros ni suma en «Hoy», «Este mes» o «Todo el tiempo», y en el cierre de un mes o de un año queda fuera para siempre. `DetailPeriod.dateInterval` cierra «hoy» en `inicio de mañana − 1 segundo` (`Yala/App/Models/SharedModels.swift`) y la fecha de un registro nuevo lleva fracciones de segundo. El segundo de menos evita contar dos veces lo fechado a medianoche, así que no basta con quitarlo: elige la salida que no rompa eso (guardar la fecha sin fracciones, o comparar por `fecha < inicio de mañana` en todos los sitios que leen el final del período, incluidos los widgets, que son espejo). Cura también `RecordsSummaryCurrencyParityTests` y `ApproximateAmountMarkTests`, que caen solo si corren en ese segundo.
4. **Lectura de un PDF real con el servidor ya desplegado** (`h-dbc9cfc438`): el barrido final no probó la lectura real de un PDF ni el emparejado con IA contra el servidor porque faltaba el despliegue; el gateway ya está desplegado en staging y producción. Comprueba con un PDF real de estado de cuenta (de prueba, nunca datos reales de Jürgen) que la lectura y el emparejado funcionan contra el servidor desplegado, desde el simulador o Yala Dev con `test@yala-app.pe`. Si falla, arregla la causa si es chica y de la app; si es del servidor o pide desplegar, anótalo con la evidencia y deja card en Backlog. No despliegues nada.
5. Pruebas nuevas en `YalaTests/DetallesConciliacionBandeja24/`. Si arreglas un ticket del backlog, muévelo a `tickets/done/`. Nota del trabajo en `tickets/done/detalles-conciliacion-y-bandeja.md`.

## Qué NO hay que tocar

- Ninguna cifra ni el emparejado de la conciliación, salvo lo que pida el punto 4 si ahí está la causa.
- El modelo y el esfuerzo de lectura de estados de cuenta (`gpt-6-luna` en razonamiento bajo).
- No despliegues la web ni el gateway: los cambios entran por PR.
- Lo del lote de grupos y saldo de tarjeta (`ConciliadorListoView`, `DraftService`, saldo inicial) y el CI.

## Cómo se sabe que está bien

- Una compra en cuotas de la Bandeja aprobada desde Yala web entra con sus cuotas, y la fila de la Bandeja avisa que va en cuotas.
- Los seis detalles de YAL-747 se ven bien en el iPhone SE en español y portugués, con letra normal y XXL (capturas antes y después).
- Un gasto apuntado en el último segundo del día sale en Registros y suma en los períodos, sin contar dos veces lo fechado a medianoche.
- La lectura de un PDF real contra el servidor desplegado queda comprobada, con su resultado y evidencia en el cierre.
- Pruebas nuevas en verde; `npm run typecheck` y `npm test` de `webapp/` en verde si tocaste la web; PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- La sesión arranca ya sobre `origin/2.4`, sin esperar el CI ni el merge de otro PR; justo antes de abrir tu PR, `git fetch` + un solo rebase sobre `origin/2.4`, y build/simulador (si aplica) una vez después. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

Resueltas en autónomo (nocturno), sin preguntar:

**D1 · ¿sobre qué base se leen las cuotas del borrador?** → Sobre #1701, mezclado en esta rama. Por qué: ese PR define la línea `cuotas:<n>:<tea>:<fecha>` que guarda el iPhone. Alternativa descartada: un formato propio, que dejaría dos.

**D2 · ¿la web necesita migración?** → No: `web_approve_inbox_draft` ya acepta los tres campos de la compra en cuotas. Solo hay que desplegar Yala web.

**D3 · ¿cómo avisa la fila?** → Una cápsula más, «12 cuotas», junto a la del origen, en iPhone y web. Alternativa descartada: meterlo en el nombre, que se corta en pantallas pequeñas.

**D4 · ¿qué dice el botón sin nada marcado?** → «Registrar», sin número y apagado; «Guardar» si queda un monto, un movimiento o un par por aplicar. Alternativa descartada: «Registrar 0».

**D5 · ¿dónde van las fechas del ciclo?** → En la primera línea de la cabecera; la barra dice «Ciclo». Por qué: al lado de «Quitar todos» no caben ni con letra normal, y el botón mide más en otros idiomas. Alternativa descartada: encoger la letra del título.

**D6 · ¿y el panel de abajo con XXL?** → El aviso largo sube a la cabecera y en el panel queda «Elige categoría». Con la letra de fábrica no cambia nada. Alternativa descartada: llevar todo el panel a la lista, que esconde el saldo.

**D7 · ¿cómo se cura el último segundo?** → Se ajusta la fecha al guardar: de 23:59:59 en punto a la medianoche se guarda 23:59:59. Por qué: los períodos cierran a esa hora en unos setenta sitios, widgets incluidos, y así no se toca ninguno ni se cuenta dos veces la medianoche. Alternativa descartada: comparar `fecha < mañana` en todos. Lo ya guardado en ese segundo no se repara.

**D8 · ¿cómo se comprueba el PDF?** → Una prueba que se corre a mano, con la app de Yala Dev contra staging, un PDF inventado y la IA de verdad. La lectura no pasa por la cuenta de Yala, así que `test@yala-app.pe` no hace falta.
