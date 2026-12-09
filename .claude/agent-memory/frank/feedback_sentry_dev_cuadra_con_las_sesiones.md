---
name: feedback-sentry-dev-cuadra-con-las-sesiones
description: Un issue de Sentry de desarrollo, o un WatchdogTermination de TestFlight en el iPhone de QA, se cuadra por minuto con las sesiones de esa hora antes de buscar el bug en la app
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "Sentry dev: cuadra con las sesiones"
---

Antes de buscar en la app un issue `environment: development` con `build_type: simulator`, cruza sus marcas de tiempo
con `git log origin/2.2` de esa franja y con la ruta del binario (`Yala.debug.dylib` + UDID del simulador) que trae el
evento.

**Why:** YALA-IOS-3/4 (2026-11-03) parecían caídas de arranque de la app; eran 12 relanzamientos de las previews de
otra sesión (cada ~6–12 s) y el commit de esa sesión ya nombraba el error. Las previews corren la app de desarrollo con
Sentry encendido (cerrado en #760). El binario Debug sí tendría símbolos, pero el simulador ya no existía.

**How to apply:** si el ritmo es «un evento cada pocos segundos durante minutos, ~1 s tras arrancar», piensa en
previews o en un bucle de lanzamientos de otra sesión. Y si el binario Debug aún existe, simboliza con él antes de que
se borre el simulador. Relacionado: [[feedback-sentry-vacio-no-descarta-un-crash]], [[reference-sentry-tokens-y-api]].

**Lo mismo en TestFlight con WatchdogTermination (2026-12-06, YALA-IOS-B, lote de estabilidad 2.3.1).** El aviso sigue
encendido en TestFlight, así que cada cierre a la fuerza del QA sobre una build de TestFlight (`terminate_app` de Device
MCP, `device-mcp-cli apps terminate`, `devicectl … SIGKILL`) llega como «cierre por memoria». Los 7 de 2.3.1 eran de la
verificación de tirones. Cómo se cuadra en minutos: las horas de las llamadas salen de las transcripciones de esas
sesiones (`~/.claude/projects/<carpeta del worktree>/*.jsonl`, buscando `terminate`), y si iOS la hubiera matado por
memoria el iPhone tendría un `JetsamEvent` a esa hora con Yala dentro (`list_crashes` de Device MCP, kind `all`). Con un
aviso de memoria baja real, mira qué pesaba en el JetsamEvent más cercano: aquel día eran `backboardd` y `avconferenced`,
la duplicación de pantalla y la grabación. Ticket del ruido: `2026-12-06-sentry-cuenta-cierres-forzados-del-qa-en-testflight`.
