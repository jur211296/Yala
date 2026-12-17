Yala
# Que los PR dejen de trabarse: cobertura de QA por fragmentos y rescate de los cinco PR que chocan solo ahí
---
toca: qa/cobertura.py, qa/validate-coverage.py, qa/cobertura-test.sh, qa/scripts/interfaz-de-lo-tocado.py, scripts/indices/generar.py, scripts/indices/indices_test.sh, qa/README.md, CLAUDE.md, .claude/commands/cerrar.md, .claude/commands/commit-one.md, .claude/commands/qa.md, .claude/commands/qa-sync.md, qa/cobertura-fragmentos/, tickets/backlog/2026-12-16-pr-sin-trabas-cobertura-por-fragmentos.md, tickets/done/2026-12-16-pr-sin-trabas-cobertura-por-fragmentos.md
depende: Yala/arreglo-prueba-deshacer-importacion-ci-2-4
cierre: cierra-sola
esfuerzo: high
card: YAL-523
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 18:24 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen lo pidió el 16-dic a las 18:17 (Lima), comentando en Linear: «estamos teniendo demasiados problemas de trabas en los PR, por qué? Encolemos solucion».

Cards (lee cada una con `tablero ver <id>`):
- **YAL-523** (card de este encargo, Alta): https://linear.app/yala-pe/issue/YAL-523
- YAL-520 (la del PR 1486, en «Espera decisión»): https://linear.app/yala-pe/issue/YAL-520

## Contexto: por qué se traban (medido el 16-dic a las 18:20 Lima)
- Hay 12 PR abiertos contra 2.4. Seis están en conflicto. Con `git merge-tree --write-tree --name-only origin/2.4 origin/<rama>` se ve que cinco chocan SOLO en un archivo de cobertura de QA:
  - 1492, 1493, 1494 y 1496 (piezas de la mascota): `qa/coverage/mascota-yala-ia.json`.
  - 1486 (Bandeja → transferencia): `qa/coverage/inbox-crud.json`. Antes chocó en `qa/coverage/fx-conversion-persistence.json`.
  - El sexto, 1498, choca en código real (`Yala/App/Views/Inbox/InboxView.swift`). No es de este encargo.
- La causa es el formato: cada `qa/coverage/<area>.json` guarda toda la cobertura en un solo string `coverage` (una línea de miles de caracteres) y listas cuyo último elemento no lleva coma. Dos PR de la misma área agregan su parte en la MISMA línea, y git no puede juntarlos nunca. La mascota se construyó en 11 piezas paralelas sobre la misma área: cada una que entra deja en conflicto a todas las demás.
- El PR 1486 tuvo dos arreglos de conflicto. Cada uno resolvió el archivo de cobertura del momento; mientras el PR seguía rojo, entró otro PR que tocaba otra área que el 1486 también edita, y volvió a chocar. Su código mezcla limpio con 2.4.
- Lo que alarga la ventana: casi todos los PR están rojos por la prueba de tiempo `LoteL30DeshacerTests/importar_yDeshacer_dejaTodoComoEstaba` (`importar < Self.tope`). La arregla la sesión `arreglo-prueba-deshacer-importacion-ci-2-4` (este encargo depende de ella). Mientras un PR sigue rojo, 2.4 recibe más merges y el choque de cobertura vuelve.
- El check `webapp` no es requerido (2.4 exige `tests`, `coverage-index` y `gateway`). Estuvo rojo en 2.4 de 05:23 a 13:55 por el rótulo es-AR «Debés». Ya está verde en 2.4. No lo toques.

## Qué se pide
### 1. Cobertura por fragmentos (la solución de fondo)
- Un PR nuevo ya no edita `qa/coverage/<area>.json`. Agrega su propio archivo `qa/coverage/<area>/<id-del-escenario>.json` con los mismos campos que aporta hoy: `scenarioIDs`, `codeGlobs` (opcional), `coverage` (su texto) y `lastVerified`. Dos PR de la misma área nunca tocan el mismo archivo.
- `qa/cobertura.py` carga el área y le suma sus fragmentos de forma determinista (orden por nombre):
  - las listas se unen sin repetidos;
  - los textos de `coverage` se juntan con « || », como hoy;
  - `lastVerified` es la fecha más nueva.
  Lo que hoy lee el área entera debe ver exactamente lo mismo que antes cuando no hay fragmentos: `qa/validate-coverage.py`, `qa/scripts/interfaz-de-lo-tocado.py` y la huella de `scripts/indices/generar.py`. Si otro consumidor lee los JSON por su cuenta (búscalo con `git grep qa/coverage`), pásalo a `cobertura.py` y anótalo.
- `qa/validate-coverage.py` valida cada fragmento: JSON válido, área existente y campos mínimos.
- Agrega el freno, para que no vuelva: en un PR (`GITHUB_EVENT_NAME=pull_request`, comparando contra el merge-base con origin/2.4), si un archivo de área ya existente agrega `scenarioIDs` o cambia su texto `coverage`, el check falla con un mensaje claro en español: «agrega un fragmento en qa/coverage/<area>/ en vez de editar <area>.json». Crear un área nueva sigue permitido. Si hace falta mover algo del área, como un glob que ya no existe, el mensaje dice cómo hacerlo con un fragmento. Si ves que el freno rompe un caso legítimo, déjalo como aviso y anótalo en «Decidido sin consultar».
- NO reescribas las áreas existentes: los textos viejos se quedan donde están.
- Pruebas: un banco nuevo en `qa/cobertura-fragmentos/` (shell o Python, como los demás bancos de qa) con estos casos:
  - un área sin fragmentos da lo mismo que antes;
  - dos fragmentos de la misma área se unen;
  - un fragmento roto falla;
  - el freno salta cuando un PR edita un área y no salta cuando agrega un fragmento;
  - simula dos ramas que agregan fragmentos a la misma área desde la misma base y comprueba que `git merge` las junta SIN conflicto. Esta es la prueba que importa.
  Cablea el banco en el job `coverage-index` solo si cabe sin tocar `.github/workflows/qa.yml` (por ejemplo, llamándolo desde `qa/cobertura-test.sh`). Si no cabe, déjalo anotado como siguiente paso.
- Actualiza las instrucciones que hoy mandan a editar `qa/coverage/<area>.json` para que digan «agrega un fragmento»: `CLAUDE.md` (regla QA, línea ~118), `.claude/commands/cerrar.md`, `commit-one.md`, `qa.md`, `qa-sync.md` y `qa/README.md`. Cambia lo mínimo.
- Abre el PR a 2.4 en auto-merge y sigue sin esperar su CI.

### 2. Rescate de los cinco PR que chocan solo en cobertura: 1486, 1492, 1493, 1494 y 1496
Para cada uno, en orden 1486, 1492, 1493, 1494, 1496:
1. Comprueba con `git merge-tree` contra origin/2.4 que el ÚNICO conflicto sea `qa/coverage/*.json`. Si hay conflicto en código, no lo toques y anótalo.
2. Trabaja en un worktree aparte de su rama (`git worktree add`; no uses el worktree de otra sesión viva) y haz `git merge origin/2.4` (merge, no rebase, para no forzar el push ni perder el auto-merge).
3. Resuelve así: el archivo de área queda IGUAL al de 2.4, y lo que ese PR le agregaba (su escenario, sus globs y su texto de cobertura, tomados del diff del PR contra su merge-base) pasa a un fragmento `qa/coverage/<area>/<id-del-escenario>.json`. No cambies nada más del PR.
4. Antes de pushear, corre en ese worktree `python3 qa/validate-coverage.py`. Con el validador viejo de 2.4, comprueba que un subdirectorio de fragmentos no da error. Si da error, ese PR no se puede rescatar todavía: no pushees, déjalo listado en el cierre con el motivo y sigue con el siguiente.
5. Push normal a su rama. Confirma que el auto-merge sigue puesto (`gh pr view N --json autoMergeRequest,mergeable`) y que GitHub ya no lo marca en conflicto.

No esperes el CI de ninguno. Con la prueba de tiempo arreglada en 2.4, deberían entrar solos.

Al terminar con 1486, comenta en YAL-520 en lenguaje de usuario qué pasó. Si quedó sin conflicto y en auto-merge, ciérrala con `tablero cerrar YAL-520 --veredicto done …` (mira `tablero cerrar --help`). Si no, déjala como está y di por qué.

## Qué NO hay que tocar
- Nada en `~/.claude/scripts` ni en centro-de-mando: el vigía de PR es de otra lane.
- `.github/workflows/qa.yml`, `qa/cuarentena.json` y las pruebas L30: son de otras sesiones.
- El código de los PR rescatados. El PR 1498.
- No reescribas el contenido de las áreas existentes.

## Cómo se sabe que está bien
- El banco nuevo pasa, y también pasan `bash qa/cobertura-test.sh`, `bash scripts/indices/indices_test.sh`, `bash qa/scripts/interfaz-de-lo-tocado-test.sh` y `python3 qa/validate-coverage.py` sobre 2.4.
- La prueba de dos ramas con fragmentos de la misma área mergea sin conflicto.
- Los PR rescatados figuran como MERGEABLE en GitHub, con el auto-merge puesto.
- No hace falta compilar la app ni encender simuladores: es Python, shell y docs.

## Pruebas y dispositivos
- Si por algo tienes que compilar, usa `xcodebuild build-for-testing -jobs 2` sin simulador encendido y `test-without-building` para las pruebas filtradas.
- Tienes permiso explícito para un segundo simulador (tope 2 en la Max, 1 en la Mini) o para el iPhone 14 de QA por DeviceMCP, aunque no deberían hacer falta. Si usas el iPhone 14:
  - Solo Debug-Dev, nunca un build Debug encima del Yala de TestFlight.
  - No toques datos reales. Los datos de prueba se llaman «PRUEBA-…» y se borran antes de cerrar.
  - Nada en Compartido ni en grupos.
  - No cierres sesión, no restaures, y no desinstales, reinstales ni actualices TestFlight.
  - No conectes ni desconectes integraciones reales. Ningún pago real.
  - Nunca uses el iPhone 18 Pro Max personal de Jürgen.
  - Yala Dev solo con test@yala-app.pe, sin pedir ni buscar su contraseña.
- Al arrancar y al cerrar, sin preguntar:
  - apaga y borra los simuladores que usaste;
  - borra el DerivedData de esta sesión;
  - borra las cachés de XcodeBuildMCP de worktrees que ya no existen;
  - quita los worktrees de rescate que creaste.
- Da siempre una descripción corta, en español, a cada comando Bash.

## Entrega
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con:
  - el antes y el después del formato;
  - la prueba de dos ramas sin conflicto;
  - una tabla de los cinco PR: qué conflicto tenían, qué se hizo y en qué estado quedaron;
  - lo que queda para el vigía de PR.
  El cierre lo enlaza.
- Al empezar, crea `tickets/backlog/2026-12-16-pr-sin-trabas-cobertura-por-fragmentos.md` (cards YAL-523 y YAL-520). Al cerrar, pásalo a `tickets/done/` con su nota.

## Cierre de las cards en Linear
- YAL-523 se cierra con `tablero cerrar YAL-523 …`.
- Repetir `tablero cerrar` con los mismos datos es seguro.
- Si sale «ATASCADA ·», no muevas la card a mano: corre `tablero-desfase --reparar`.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o la más robusta, y lo anotas.
- Lo que pueda gastar dinero (API de pago, créditos de uso, servicios con cobro) NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice el código de 2.4, gana lo que veas en 2.4 si es más nuevo: anota la contradicción. Si un PR ya se mergeó o se cerró, sáltalo y dilo.
- Haz un solo rebase de tu rama sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. El PR va a 2.4 en auto-merge, con `Part of YAL-523` en el cuerpo. La sesión cierra sin esperar el CI ni el merge.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar».
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Termina con /cerrar-total.
