Yala
# Que activar la parte personal desde una cuenta de solo Grupos use la conversación de la bienvenida 2.3
---
toca: Yala/App/Logic/FullModeActivationFlowLogic.swift,Yala/App/Logic/OnboardingStepPlan.swift,Yala/App/Logic/OnboardingAccountChoiceLogic.swift,Yala/App/Views/Onboarding/,YalaTests/ActivarParteQAGuiado23/,YalaUITests/ActivarParteQAGuiado23/,tickets/backlog/2026-11-30-activar-parte-personal-bienvenida-2-3.md,tickets/done/2026-11-30-activar-parte-personal-bienvenida-2-3.md
esfuerzo: high
cierre: cierra-sola
depende: Yala/primeros-pasos-bugs-qa-guiado-2-3
---

Pedido de Jürgen (30-nov, noche): antes de la subida de mañana, pasar a 2.3 y resolver el onboarding viejo que sale al activar la parte personal.

## Contexto
Card «Activar la parte personal desde una cuenta de solo Grupos usa el onboarding viejo de 4 pasos, no la bienvenida 2.3» (`tablero ver <id>`, búscala por título; estaba en 2.4 con prioridad alta por decisión de Jürgen). Visto en el iPhone 14 (14-nov): al activarla aparece «¿Qué te gustaría hacer con Yala?» en vez de la conversación de la bienvenida 2.3. Mira `docs/onboarding-2-3/SPEC.md` y la bienvenida ya implementada.

## Qué se pide
1. `git fetch`, trabaja sobre `origin/2.3`. Lleva ese caso a la conversación de la bienvenida 2.3 reutilizando lo que ya existe: sin pantallas nuevas ni textos nuevos fuera del SPEC.
2. Si el caso exige una decisión de diseño que el SPEC no cubre, no la inventes: deja la maqueta en un artifact visual de Claude, no cambies ese flujo, deja la card abierta en 2.4 con la pregunta clara y dilo en el cierre. Si el SPEC alcanza, implementa y prueba (XCUITest de la cuenta de solo Grupos que activa la parte personal).
3. Card a done con evidencia, o «in qa» a Jürgen con guion corto (el iPhone real con cuenta de solo Grupos, si hace falta).
- Prueba sola al máximo, con simulador, pruebas y capturas, con el criterio de `/barrido-qa`. Solo pasa a «in qa» asignada a Jürgen la parte que sí o sí pide un iPhone real, con un guion corto; lo demás pasa a done con evidencia. Jürgen prueba la build 14 mañana.
- Puedes usar el iPhone 14 real por DeviceMCP. En la Max puedes usar un segundo simulador además del de otra sesión; en la Mini, uno solo.
- Pipeline serial: limpiar, compilar con `xcodebuild -jobs 2` sin simulador encendido, encender uno, probar, apagarlo. Al arrancar y al cerrar borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen; no toques las de un worktree vivo.
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final. Ninguna espera de más de 3 min sin escribir avance.
- Los tests nuevos van en la subcarpeta propia de `toca:`. Todo ticket nuevo tiene card: crea o enlaza la card de cada ticket nuevo.
- Si necesitas un archivo fuera de `toca:`, mira con `mirar` y `gh pr list` que nadie más lo toque; si no choca y el cambio es menor, hazlo y anótalo en «Decidido sin consultar».
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Qué NO hay que tocar
- Solo lo de `toca:`. Nada de producción ni de App Store Connect. No subas builds. Sin firma de IA en commits ni en el PR.

## Cómo se sabe que está bien
- La prueba del caso en verde, y captura de antes y después (`capturas/antes.png`, `capturas/despues.png`) si se ve.
- Un PR contra 2.3 en auto-merge. Espera como máximo ~5 min por si choca con otro PR y cierra sin esperar el CI.
- Si el trabajo queda completo, termina con `/cerrar-total`. Cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada». Todo en español neutro latinoamericano. Apaga y borra los simuladores que usaste.
- Si hay una decisión vital que no puedes resolver: es nocturno, así que checkpoint recuperable sin completar lo incompleto y card «Espera decisión» para Jürgen.

## Paso 0

Decisiones resueltas antes de escribir código (sesión nocturna, auto-contestadas):

1. **¿Alcanza el SPEC?** Sí. Y23-04 dice que la conversación «termina en la llegada (Y23-05)»; la activación es el
   alta de la parte personal de quien ya usa Grupos. No hacen falta pantallas ni textos nuevos: se monta la
   conversación existente dentro de la hoja de activación, y lo que va detrás (pregunta del historial de grupos,
   promoción de la cuenta) se queda como está.
2. **Qué recorridos cambian:** los tres que hoy abren el onboarding viejo desde solo Grupos (iCloud privado, cuenta en
   la nube y «Restaurar» sin datos completos). El recorrido `legacyOnboarding` (sesión que NO es solo Grupos) no se toca.
3. **Prefill:** la conversación se usa tal cual: propone el nombre que trae la cuenta de Apple o Google (y, si no lo
   trae, el nombre que la persona usa en Grupos) y la moneda de la región, con «Otra moneda» para cambiarla. No
   recibe el resumen de iCloud ni propone su moneda: la regla del 13-nov para la conversación («que pregunte todo»),
   fijada por un test.
4. **Orden del cierre:** la conversación entrega su guardado a la activación (como hacía `beforeCommit`), así la
   promoción a la nube sigue yendo antes de escribir nada personal.
5. **Primeros pasos:** como la conversación no crea cuenta, al terminar una activación nueva se marca la instalación
   como nueva de 2.3 para que aparezca el mazo (paso 1: crea tu primera cuenta). Tras «Restaurar» no: es una vuelta.
   No se arma la oferta de prueba del alta (la activación nunca la tuvo; el mazo trae su propio momento).
6. **Telemetría:** el guardado de la conversación cuenta como `fullActivation`, no como alta nueva, igual que antes.
7. **Tests obsoletos:** las tres suites XCUITest que probaban el onboarding viejo entrando por la activación ya no
   tienen camino; se retiran y se ajustan las dos que esperaban el botón del onboarding viejo.
