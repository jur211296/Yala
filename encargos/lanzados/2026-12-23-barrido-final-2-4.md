Yala
# Barrido final de Yala 2.4 tras los lotes, la mascota, dinero y cuotas
---
card: YAL-734
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
pruebas-ui: si
pruebas-pesadas: si
depende: Yala/lote-pruebas-y-repo-2-4, Yala/lote-chico-conciliacion-bandeja, Yala/conciliacion-ia-parejas, Yala/conciliacion-cuotas, Yala/mascota-esperas-2-asistentes-pieza-comun, Yala/mascota-esperas-3-voz-foto-aviso-banco, Yala/mascota-esperas-4-cuenta-icloud-nube-divisa-invitacion, Yala/dinero-1-devoluciones, Yala/dinero-2-grupos-ventas-tarjetas-panel, Yala/nocturna-interfaz-vuelve-a-correr
toca: tickets/done/barrido-final-2-4.md
---

Escrito: 2026-12-23. Jürgen lo pidió ese día (t2558u: «metamos al final de la cola un barrido y luego una sesion que espere que entre todo, solucione los conflictos, espere y cierre bien 2.4 y suba a testflight esa version»; t2559u: el lote de pruebas va «antes del barrido»). Es la tercera de cuatro sesiones del cierre de 2.4. La cola hace que arranque cuando hayan cerrado las sesiones de las que depende. La sesión siguiente, cierre de 2.4 y TestFlight (YAL-735), espera a que esta cierre.

## Contexto

- El barrido anterior de 2.4 es el de antes de la build 7 (`tickets/done/barrido-qa-2-4-pre-build7.md`, `docs/qa/testflight-2-4-build-7/`). Úsalo como formato, junto con `docs/qa/barrido-2-3-1-antes-primer-testflight/`.
- Desde la build 7 entraron o van a entrar, entre otros: la lectura de PDF de conciliación, el benchmark (sin cambio de modelo: queda `gpt-6-luna` en razonamiento bajo, decisión de Jürgen t2559u), la Gota en la Bandeja, al conciliar y en «Empieza con tu último mes» (#1679), la conciliación inteligente con IA y la de cuotas, las sesiones 2 a 4 de la mascota, los dos lotes de dinero, el lote chico de conciliación y Bandeja, y el lote de pruebas y repo. Arma tú la lista real.
- Al escribir esto seguían abiertos contra `2.4`: #1653, #1664, #1671, #1676, #1678 y #1679.

## Qué se pide

0. Paso 0: `git fetch`. `gh pr list -R jur211296/Yala --state open --base 2.4`. Si algún PR de 2.4 sigue abierto porque su CI seguía corriendo, mira su estado: si está verde y sin merge, activa o completa el auto-merge; si volvió a rojo, clasifícalo (falso: re-run; real: arreglo chico en su rama) y deja el CI en marcha con auto-merge. No esperes a que entre: anota cuáles quedan abiertos para la sesión de cierre. Arma la lista de lo mergeado desde la build 7 con `git log --first-parent --oneline` y anota el commit exacto que mides.
1. Usa la skill /barrido-qa si existe. Orden: primero lo que se pueda en Yala Dev (staging) y simulador; después lo de un solo dispositivo; al final dos dispositivos.
2. Recorre lo nuevo desde la build 7 en iPhone chico y grande, claro y oscuro, es-419, en y pt-BR en lo que cambió, y texto grande (XXL) en lo nuevo: conciliación con PDF, conciliación con IA y cuotas, la Gota en la Bandeja, esperas y asistentes, los lotes de dinero (devoluciones, grupos, ventas, tarjetas, Panel), el lote chico de conciliación y Bandeja («Claude, ChatGPT o Grok», aviso de signos invertidos en tarjeta, transferencias con nombre, tiempo agotado en «Empieza con tu último mes», Bandeja vacía con letra grande, gesto final al conciliar).
3. Regresión corta de lo que sigue funcionando: entrada, Panel, Registros, Presupuestos, Planificación, Ajustes, Grupos, cuotas, metas, importar y exportar, Bandeja, volver del fondo.
4. Pruebas automáticas: la suite unitaria completa UNA sola vez sobre el commit medido (compilar una vez con `build-for-testing` y correr con `test-without-building`), las pruebas de interfaz críticas de lo nuevo (tope 30 min) y `npm test` de `webapp/` si cambió algo de la web. Una prueba que falla 2 veces por timeout se anota como inestable y se sigue.
5. LECCIÓN FIJA DE BARRIDOS: ante un fallo grave encontrado en el barrido, primero mídelo contra la versión publicada (producción, 1.0; averigua cuál con `asc`) y contra la build 7 de 2.4, y registra la evidencia (captura, commit, si viene de antes o entra con qué PR) antes de decidir si entra en un arreglo o bloquea la subida.
6. Arreglos: solo un arreglo trivial (pocas líneas, sin servidor ni esquema) puede entrar en el PR de esta sesión, con su prueba filtrada. Si hay bugs reales, no los arregles aquí: abre tickets en Backlog (`tablero crear --proyecto Yala --version 2.4 --cierre cierra-sola --relacionada-con YAL-734 --agente frank`) o repórtalos con severidad.
7. Si hay bloqueantes reales que impidan subir a TestFlight, señálalo claramente con `BLOQUEANTE:`.
8. Informe en `tickets/done/barrido-final-2-4.md` con el commit medido, la lista de PR desde la build 7, los PR que siguen abiertos, lo probado por área, hallazgos con severidad, cards creadas y la línea explícita «La subida puede seguir: sí/no, porque…». Entrégalo también como artifact visual de Claude con capturas frescas.

## Seguridad iPhone 14 QA / Yala Dev (obligatoria)

- En el iPhone 14 de QA solo se instala Debug-Dev, nunca un build Debug sobre el Yala de TestFlight. Cuenta de pruebas: `test@yala-app.pe` en Yala Dev.
- Datos de prueba solo con prefijo «PRUEBA-…» y borrados antes de cerrar (la lista de lo creado y borrado va en el cierre).
- Nunca tocar Shared/grupos ni datos reales. Nunca cerrar sesión ni desinstalar, reinstalar o actualizar TestFlight. Nunca tocar el iPhone personal de Jürgen.
- Esquema de iCloud solo en Development; nada en producción.
- Permiso explícito para un segundo simulador (tope: 2 simuladores en la Max y 1 en la Mini) o el iPhone 14 de QA (UDID `00008110-001A35A6267A401E`) por DeviceMCP con las reglas de arriba. Si el iPhone 14 está ocupado, sigue con otra cosa.
- Al arrancar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen; apaga y borra los simuladores usados, sin preguntar.

## Qué NO hay que tocar

- `toca:` solo `tickets/done/barrido-final-2-4.md`. No toques código productivo salvo un arreglo trivial; cada ampliación puntual va anotada en el cierre.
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

- **Qué se mide:** `origin/2.4` más los 17 PR abiertos, juntos en local. Sin ellos no hay casi nada nuevo que barrer.
- **Choques entre PR:** se resuelven solo en local, sin commit ni push. El gate no se salta.
- **Rojos de CI sin máquina:** se relanzan. No se espera su CI.
- **iPhone 14:** no se usa. Lo que lo necesita pide un pago real o el servidor sin desplegar.
