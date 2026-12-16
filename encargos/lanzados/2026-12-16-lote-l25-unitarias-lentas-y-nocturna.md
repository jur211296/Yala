Yala
# Lote L25 parte 1 · Las 8 pruebas unitarias lentas del CI y la nocturna sin simulador válido
---
toca: YalaTests/AccountDeletionDebtLogicTests.swift, YalaTests/MetricsSignalsHaveEmittersTests.swift, YalaTests/CloudSync/AttestWiringTests.swift, YalaTests/PrivacyCopyForbiddenPhrasesTests.swift, YalaTests/RecordsBulkUndo23Tests.swift, .github/workflows/qa.yml, tickets/backlog/2026-12-15-lote-l25-unitarias-lentas-y-nocturna.md, tickets/done/2026-12-15-lote-l25-unitarias-lentas-y-nocturna.md
cierre: cierra-sola
esfuerzo: high
card: YAL-113
escrito: 2026-12-15
pruebas-ui: no
pruebas-pesadas: si
---

Escrito el 15-dic 2026 (Lima), en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó encolarlo el 15-dic a las 16:16 (en chat: «mete un barrido, luego un testflight y luego encola todos los lotes ya armados y todos los bugs sueltos medios»). Es la parte 1 de 2 del lote L25 del roadmap de 2.4 (puesto 39). card YAL-113, https://linear.app/yala-pe/issue/YAL-113. La parte 2 (YAL-39, el CI que recompila todas las unitarias) va en su propia sesión después de esta, porque las dos tocan `.github/workflows/qa.yml`. Unas 2 h.

## Contexto
Nueve cards: las 8 pruebas unitarias lentas (YAL-101 groupsOnly_debt_legacy_debtAndLegacyButNoFrozen, 86 s una vez; YAL-99 everyGroupsSyncBreadcrumbHasACaller, 17-24 s; YAL-94 everyMetricsCanaryHasAnEmitter, 55-75 s; YAL-96 everyProductionConstruction_passesAnAttestProvider, 53-56 s; YAL-100 noLocalizedString_promisesDataNeverLeavesTheDevice, 16-22 s; YAL-98 personalChannelConstructions_passTheSessionRenewalWitness, 22-23 s; YAL-97 productionConstructions_injectTheLiveProvider_neverAnExplicitNil, 50-57 s; YAL-95 thousandsOfRecords_captureAndUndoStayCheap, 48-67 s) y YAL-36 (en la imagen nueva del runner, el Xcode del CI ya no ve iOS 27.0 y la interfaz no carga en 27.2: la nocturna se queda sin correr la interfaz). Viven en AccountDeletionDebtLogicTests, MetricsSignalsHaveEmittersTests, AttestWiringTests, PrivacyCopyForbiddenPhrasesTests y RecordsBulkUndo23Tests. Lee cada card con `tablero ver <card>` y su ticket si lo nombra (YAL-101, YAL-99, YAL-94, YAL-96, YAL-100, YAL-98, YAL-97, YAL-95, YAL-36), y mide primero en origin/2.4 que el problema siga: si una ya no pasa, no la toques y dilo en el cierre con la evidencia.

Revisado el 15-dic: ninguna está hecha.

## Qué se pide
1. Cada prueba lenta baja a menos de 5 s en la Mini sin perder lo que cuida: si recorre el código fuente, que lo lea una vez y lo comparta; si arma datos grandes, que use lo mínimo que discrimina. Mide antes y después (3 corridas cada una).
2. Cada prueba sigue cayendo si se rompe lo que cuida: un mutante por archivo, probado y revertido.
3. YAL-36: la nocturna elige un simulador y un iOS que existan en la imagen del runner (sin fijar una versión que desaparece), y falla con el motivo claro si no hay ninguno. Comprueba la sintaxis del workflow (`actionlint` si está) y deja el cambio listo para la próxima nocturna.

## Cómo se sabe que está bien
- Tabla en el artifact: cada prueba, tiempo antes y después, y su mutante.
- La suite unitaria completa en verde una vez antes del PR.
- Cada card cerrada con `Part of` en el PR.

## Qué NO hay que tocar
- El código de la app: solo pruebas y el workflow. Las demás partes de `qa.yml` (jobs de PR, caché) son de la parte 2: no las cambies.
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
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con la tabla de tiempos de cada prueba antes y después, los mutantes y el cambio de la nocturna explicado en simple. El cierre lo enlaza.
- Al empezar, crea `tickets/backlog/2026-12-15-lote-l25-unitarias-lentas-y-nocturna.md` (card YAL-113, https://linear.app/yala-pe/issue/YAL-113); al cerrar, pásalo a `tickets/done/2026-12-15-lote-l25-unitarias-lentas-y-nocturna.md` con su nota (qué se hizo, capturas, «Decidido sin consultar»).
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

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Dónde se comparte la lectura del código?** → Dentro de cada archivo de prueba, con una propiedad estática que se llena una vez.
Por qué: leer los 2.148 archivos cuesta 0,08 s; lo caro es lo que cada prueba hace con ellos. Alternativa descartada: un lector común para todas las pruebas; sale del `toca` y no ahorra.

**D2 · ¿Cómo se acelera sin mirar menos?** → Un filtro previo exacto por archivo (si el texto crudo no contiene el nombre, el archivo no puede tener la infracción) y después la misma comprobación de siempre. Ninguna prueba deja de recorrer archivos.

**D3 · Registros en lote (YAL-95)** → menos registros, elegidos midiendo con el defecto puesto; los techos se ajustan a ese tamaño.

**D4 · YAL-101 (86 s una vez)** → se mide primero en las nocturnas. Si fue el runner congelado, no se toca.

**D5 · YAL-36 (nocturna)** → se mira qué simulador usó cada nocturna. Si ya corre, no se toca `qa.yml` («si una ya no pasa, no la toques»).

**D6 · Los 5 s «en la Mini»** → la sesión corre en la Max; se mide ahí, 3 corridas antes y 3 después, y se deja margen. La Mini está ocupada con otra sesión de Yala.
