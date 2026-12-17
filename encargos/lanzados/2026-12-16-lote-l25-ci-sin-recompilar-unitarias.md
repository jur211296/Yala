Yala
# Lote L25 parte 2 · CI de PR: que un cambio de declaración no recompile las 11 000 pruebas unitarias
---
toca: .github/workflows/qa.yml, Yala.xcodeproj/project.pbxproj, docs/ci/, tickets/backlog/2026-12-15-lote-l25-ci-sin-recompilar-unitarias.md, tickets/done/2026-12-15-lote-l25-ci-sin-recompilar-unitarias.md
cierre: cierra-sola
esfuerzo: high
card: YAL-39
escrito: 2026-12-15
pruebas-ui: no
depende: Yala/lote-l25-unitarias-lentas-y-nocturna
---

Escrito el 15-dic 2026 (Lima), en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó encolarlo el 15-dic a las 16:16 (en chat: «mete un barrido, luego un testflight y luego encola todos los lotes ya armados y todos los bugs sueltos medios»). Es la parte 2 de 2 del lote L25 del roadmap de 2.4 (card paraguas YAL-113). card YAL-39, https://linear.app/yala-pe/issue/YAL-39. Espera en la cola a que cierre la parte 1 (`Yala/lote-l25-unitarias-lentas-y-nocturna`), porque las dos tocan `qa.yml`. Unas 2 h.

## Contexto
YAL-39, medido el 25-nov en la Mini: con la caché del DerivedData útil, un PR que solo cambia el interior de funciones compila en ~1 min, pero un PR real de funcionalidad tardó 518 s, lo mismo que un build entero: cualquier cambio de declaración en el módulo Yala obliga a recompilar YalaTests completo (~11 000 casos, un solo target). En el CI son ~25-30 min y la mediana del PR pasa de 40. Lee cada card con `tablero ver <card>` y su ticket si lo nombra (YAL-39), y mide primero en origin/2.4 que el problema siga: si una ya no pasa, no la toques y dilo en el cierre con la evidencia.

## Qué se pide
1. Medir primero, con datos: tiempo de compilación de las pruebas en el CI para un PR que cambia una declaración, hoy.
2. Proponer y construir la opción más simple que lo baje de forma medible (por ejemplo, partir el target de pruebas, compilar las pruebas solo de lo que cambió, o ajustar la caché), sin perder pruebas: el número de casos que corre el CI es el mismo antes y después.
3. Si la opción buena exige cambios grandes en `project.pbxproj` que chocan con otras sesiones, construye la parte segura y deja el resto como propuesta en el artifact con su medición.
4. Documento corto en `docs/ci/` de cómo queda.

## Cómo se sabe que está bien
- Medición antes y después en el CI (dos PR de prueba o dos corridas del job): minutos de compilación de pruebas y número de casos, igual en ambos.
- El CI del propio PR corre en verde con la estructura nueva (sin esperarlo para cerrar: el cierre deja dicho qué corrida lo comprueba).
- La card cerrada con `Part of` en el PR.

## Qué NO hay que tocar
- El código de la app y las pruebas en sí (solo su organización). La nocturna y su simulador, que arregló la parte 1.
- Datos reales de Jürgen: no se tocan. Nada en el esquema de iCloud de producción (el esquema va solo a Development; un despliegue a producción solo lo hace Dan con autorización).
- iPhone 14 de QA (cuenta real de Jürgen con TestFlight): no modificar datos existentes; datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar (la lista de lo creado y borrado va en el cierre); nada en Compartido ni en grupos; no cerrar sesión, no forzar restaurar, no desinstalar, reinstalar ni actualizar TestFlight; no conectar ni desconectar integraciones reales; ningún pago real.
- Nunca instales un build Debug sobre el Yala de TestFlight del iPhone 14: solo Debug-Dev. Nunca el iPhone 18 Pro Max personal de Jürgen.
- Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Nada de producción, App Store Connect, despliegues de gateway, web o Supabase: si algo necesita despliegue, queda anotado para Dan en el cierre.
- Nunca declares ni toques Yala/, YalaTests/, YalaUITests/ ni tickets/ enteros. Fuera del toca solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.

## Pruebas y dispositivos
- Compila UNA vez con `xcodebuild build-for-testing -jobs 2` (simulador por su id, no el genérico, y `-derivedDataPath` propio) sin simulador encendido; después enciende, corre cada prueba filtrada con `test-without-building -only-testing:…` y apaga. Recompila solo si cambia el código. Si `qa/scripts/pruebas-rapidas.sh` está en la base, es la forma normal. La suite completa, una sola vez antes del PR.
- Permiso explícito para un segundo simulador (tope 2 en la Max, 1 en la Mini) o para el iPhone 14 de QA por DeviceMCP, solo con Debug-Dev y con las reglas de arriba. Si el iPhone 14 está ocupado (candado: `python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador; no reintentes en bucle.
- Al arrancar y al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.

## Entrega
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con los minutos de CI antes y después, el número de pruebas igual, y la estructura nueva explicada en simple. El cierre lo enlaza.
- Al empezar, crea `tickets/backlog/2026-12-15-lote-l25-ci-sin-recompilar-unitarias.md` (card YAL-39, https://linear.app/yala-pe/issue/YAL-39); al cerrar, pásalo a `tickets/done/2026-12-15-lote-l25-ci-sin-recompilar-unitarias.md` con su nota (qué se hizo, capturas, «Decidido sin consultar»).
- En el cuerpo del PR, `Part of` con cada card que cierre.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción más robusta y lo anotas. Ninguna sesión inventa diseño: lo que no esté decidido queda como propuesta en el artifact y en «Decidido sin consultar».
- Si algo de este encargo contradice un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- Haz un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Termina con /cerrar-total.

## Paso 0

- Medir primero en el runner, con una rama de medición que no se mergea.
- La premisa es cierta a medias: solo recompila todo si cambia la interfaz a nivel de fichero de la app.
- Construir lo que no toca `project.pbxproj` ni los nombres de las pruebas; lo demás, propuesta con su medición.
