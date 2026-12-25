Yala
# Barrido de Yala 2.4 después de los tres lotes, antes de la nueva subida a TestFlight
---
card: YAL-765
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-24
pruebas-ui: si
pruebas-pesadas: si
depende: Yala/grupos-y-saldo-de-tarjeta, Yala/detalles-conciliacion-y-bandeja, Yala/revision-nocturna-y-ci
toca: tickets/done/barrido-2-4-tras-los-tres-lotes.md
---

Escrito: 2026-12-24. Jürgen pidió ese día, después de todo lo de 2.4, «un barrido y una subida nueva a TestFlight que asegure que tiene todo 2.4» (t2572u), y al preguntarle qué entra antes eligió «Sumar los 3 lotes de la mañana»: «Lanza también los 3 lotes de la mañana (grupos y saldo, detalles de conciliación y Bandeja, y revisión nocturna y CI) antes del barrido y TestFlight» (t2572s13927). Esta es la cuarta de las cinco sesiones. La cola hace que arranque cuando hayan cerrado los tres lotes (grupos y saldo de tarjeta, detalles de conciliación y Bandeja, y revisión nocturna y CI). La sesión siguiente, cierre de 2.4 y nueva subida a TestFlight, espera a que esta cierre.

## Contexto

- El barrido anterior de 2.4 es el de antes de la build 8 (`tickets/done/barrido-final-2-4.md`, `docs/qa/testflight-2-4-build-8/`). Úsalo como formato.
- La build 8 de 2.4 salió de `43f2da0e3`. Desde entonces entraron o van a entrar, entre otros: el saldo inicial de tarjeta en cuotas con dos teléfonos sin conexión (#1699), la preparación de los canales de difusión y el retiro inmediato de la tarjeta del correo (#1702), la bajada del CI (#1704), y los PR que seguían abiertos al escribir esto: #1705 (un solo aviso si el correo llega antes que Apple Pay), #1703 (abrir y cerrar la tarjeta del correo por canal, apagado), #1701 (conciliación y Bandeja después de TestFlight), #1700 (comprobación corta por zona y SECURITY.md) y #1695 (montador del video demo, solo docs), más los PR de los tres lotes anteriores. El destrabe nocturno de las 21:00 recoge los PR frenados por falta de máquina. Arma tú la lista real.
- Los tres lotes anteriores arreglan: pagos de grupo unidos a un cargo, repartos de grupo editados a la vez desde la web, saldo inicial con dos teléfonos sin conexión, cuotas guardadas desde la web, los seis detalles de YAL-747, el último segundo del día, la nocturna de interfaz y avisos del CI.

## Qué se pide

0. Paso 0: `git fetch`. `gh pr list -R jur211296/Yala --state open --base 2.4`. Si algún PR de 2.4 sigue abierto porque su CI seguía corriendo, mira su estado: si está verde y sin merge, activa o completa el auto-merge; si volvió a rojo, clasifícalo (falso: re-run; real: arreglo chico en su rama) y deja el CI en marcha con auto-merge. No esperes a que entre: anota cuáles quedan abiertos para la sesión de cierre. Arma la lista de lo mergeado desde la build 8 con `git log --first-parent --oneline` y anota el commit exacto que mides.
1. Usa la skill /barrido-qa si existe. Orden: primero lo que se pueda en Yala Dev (staging) y simulador; después lo de un solo dispositivo; al final dos dispositivos.
2. Recorre lo nuevo desde la build 8 en iPhone chico y grande, claro y oscuro, es-419, en y pt-BR en lo que cambió, y texto grande (XXL) en lo nuevo, incluidos los arreglos de los tres lotes: pagos de grupo unidos a un cargo y su descarte, repartos de grupo editados desde la web, saldo inicial de tarjeta en cuotas, cuotas de la Bandeja guardadas desde la web y aviso de cuotas en la fila, los seis detalles de textos y pantalla chica, un gasto del último segundo del día, y la tarjeta del correo y los avisos de Apple Pay + correo.
3. Regresión corta de lo que sigue funcionando: entrada, Panel, Registros, Presupuestos, Planificación, Ajustes, Grupos, cuotas, metas, importar y exportar, Bandeja, conciliación, volver del fondo.
4. Pruebas automáticas: la suite unitaria completa UNA sola vez sobre el commit medido (compilar una vez con `build-for-testing` y correr con `test-without-building`), las pruebas de interfaz críticas de lo nuevo (tope 30 min), y `npm test` de `webapp/` y del `gateway/` si cambiaron. Una prueba que falla 2 veces por timeout se anota como inestable y se sigue.
5. LECCIÓN FIJA DE BARRIDOS: ante un fallo grave encontrado en el barrido, primero mídelo contra la versión publicada (producción, 1.0; averigua cuál con `asc`) y contra la build 8 de 2.4, y registra la evidencia (captura, commit, si viene de antes o entra con qué PR) antes de decidir si entra en un arreglo o bloquea la subida.
6. Arreglos: solo un arreglo trivial (pocas líneas, sin servidor ni esquema) puede entrar en el PR de esta sesión, con su prueba filtrada. Si hay bugs reales, no los arregles aquí: abre tickets en Backlog (`tablero crear --proyecto Yala --version 2.4 --cierre cierra-sola --agente frank`) o repórtalos con severidad.
7. Si hay bloqueantes reales que impidan subir a TestFlight, señálalo claramente con `BLOQUEANTE:`.
8. Informe en `tickets/done/barrido-2-4-tras-los-tres-lotes.md` con el commit medido, la lista de PR desde la build 8, los PR que siguen abiertos, lo probado por área, hallazgos con severidad, cards creadas y la línea explícita «La subida puede seguir: sí/no, porque…». Entrégalo también como artifact visual de Claude con capturas frescas. Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.

## Seguridad iPhone 14 QA / Yala Dev (obligatoria)

- En el iPhone 14 de QA solo se instala Debug-Dev, nunca un build Debug sobre el Yala de TestFlight. Cuenta de pruebas: `test@yala-app.pe` en Yala Dev.
- Datos de prueba solo con prefijo «PRUEBA-…» y borrados antes de cerrar (la lista de lo creado y borrado va en el cierre).
- Nunca tocar Shared/grupos ni datos reales. Nunca cerrar sesión ni desinstalar, reinstalar o actualizar TestFlight. Nunca tocar el iPhone personal de Jürgen.
- Esquema de iCloud solo en Development; nada en producción.
- Permiso explícito para un segundo simulador (tope: 2 simuladores en la Max y 1 en la Mini) o el iPhone 14 de QA (UDID `00008110-001A35A6267A401E`) por DeviceMCP con las reglas de arriba. Si el iPhone 14 está ocupado, sigue con otra cosa.
- Al arrancar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen; apaga y borra los simuladores usados, sin preguntar.

## Qué NO hay que tocar

- `toca:` solo `tickets/done/barrido-2-4-tras-los-tres-lotes.md`. No toques código productivo salvo un arreglo trivial; cada ampliación puntual va anotada en el cierre.
- No subas nada a TestFlight: eso lo hace la sesión siguiente.
- No despliegues gateway, web, conector ni Supabase. Los `.ckdb` sin commitear de `~/Yala` no se tocan.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Esta sesión sí puede mirar el estado de los PR abiertos de 2.4 para clasificarlos, pero no se queda esperando su CI ni su merge.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

- **¿Qué código se mide?** `2.4` con los tres lotes sumados en local: seguían abiertos y son lo que había que barrer. No se sube.
- **¿Se instala algo en el iPhone 14?** No. Lo nuevo que lo necesita (aviso único, canales) depende de desplegar el gateway.
- **¿Qué interfaz corre en 30 min?** La que pasa por lo tocado y grupos; con lo que sobró, cuotas, importar, tarjetas en vivo, metas y
  asistente de presupuesto.
- **¿Se arregla algo aquí?** No: el único hallazgo nuevo es de diseño y va en YAL-771.
