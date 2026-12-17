Yala
# Barrido completo de 2.4 antes del build 5: destrabar y mergear todos los PR abiertos, probar la app y arreglar lo que salga
---
toca: docs/qa/barrido-2-4-build-5/, YalaUITests/BarridoQA24/Build5/, tickets/backlog/2026-12-16-barrido-qa-2-4-build-5-hallazgos.md, tickets/done/2026-12-16-barrido-qa-2-4-build-5-hecho.md
depende: Yala/cierre-privado-quitando-medir-sin-xcuitest, Yala/monto-cursor-solo-pedido-resto-parte-2, Yala/pr-sin-trabas-cobertura-por-fragmentos
cierre: cierra-sola
esfuerzo: high
card: YAL-524
escrito: 2026-12-16
pruebas-ui: si
pruebas-pesadas: si
---

Escrito: 2026-12-16 20:15 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen lo pidió el 16-dic a las 20:11 (Lima), en chat: «pero si te dije que queria que entre todo. Encola un barrido y luego un testflight que arregle todo lo que tenga que arreglar y espere todo lo que deba esperar pero quiero despertar y tener un build 5 con TODO lo desarrollado dentro.» card YAL-524, https://linear.app/yala-pe/issue/YAL-524. Esta es la primera de dos sesiones: el barrido y destrabe. La subida (Yala/subida-testflight-2-4-build-5, card YAL-525) va detrás y no arranca hasta que esta cierre. Nadie contesta preguntas de noche: elige lo recomendado y anótalo en «Decidido sin consultar» (salvo lo que gaste dinero, ver «Qué NO hay que tocar»).

## EXCEPCIÓN EXPRESA DE JÜRGEN A LA REGLA DE NO ESPERAR CI NI MERGE
Las reglas de siempre dicen «nunca esperes el CI ni el merge de otro PR». Para ESTA sesión, y solo esta, Jürgen ordenó lo contrario: arregla todo lo que tenga que arreglar y espera todo lo que deba esperar (CI, merges) hasta que TODOS los PR desarrollados de 2.4 estén mergeados en origin/2.4. Esta orden manda sobre el pie de reglas genérico y sobre «auto-merge sin esperar»: aquí SÍ esperas. Esta sesión no cierra mientras quede un PR de 2.4 abierto que se pueda salvar.

## Qué se pide
### Fase A · Destrabar y mergear todo (primero)
1. Foto inicial. git fetch. Lista los PR abiertos contra 2.4 con gh pr list -R jur211296/Yala --state open --base 2.4 --json number,title,mergeable,mergeStateStatus,headRefName,statusCheckRollup. Al encolar esto estaban abiertos (20:15 Lima):
   - Piezas de la mascota que faltan del build 4: #1492 (chat), #1493 (vacíos, carga lenta, errores y Ajustes > Yala IA), #1494 (presupuestos, estadísticas, hitos y Yala Pro), #1496 (íconos de ayuda en Ajustes, Grupos y el resto).
   - Bandeja: #1486 (guardar un movimiento detectado como transferencia) y #1498 (el aviso abre la Bandeja con la fila resaltada). #1498 está en CONFLICTO de código real (InboxView.swift): hay que resolverlo a mano, conservando el rediseño compacto de la Bandeja que ya entró (#1501) y la intención de #1498.
   - Lotes y bugs: #1510 (Volver a Pro y comparación de oferta), #1511 (grupos: buscar gastos e invitar por correo), #1513 (vuelta a iCloud de una cuenta migrada), #1514 (CI sin recompilar unitarias), #1519 (monto sin perder teclas y iPad), #1520 (arreglo del tope de tiempo del lote L30, que deja en rojo las pruebas de casi todos los demás).
   - #1516: el PR de versión e inventario de la subida del build 4. Debe entrar también (el build 5 sube la versión encima).
   - Los PR que abran las sesiones que corren antes de esta (cierre-privado-quitando-medir-sin-xcuitest, monto-cursor-solo-pedido-resto-parte-1 y parte-2, pr-sin-trabas-cobertura-por-fragmentos) y cualquier arreglo-pr-N-conflicto-K que el vigía haya encolado. Mira python3 ~/.claude/scripts/coordinador.py estado para no duplicar lo que otra sesión ya está arreglando.
   Decisión ya tomada de #1511 (invitar por correo): Jürgen eligió la opción B. La opción C va en una card aparte en Backlog; no la construyas aquí.
2. Orden: primero #1520 (si no ha entrado: es el arreglo de la prueba de tiempo que pone rojo a los demás). Luego los demás, empezando por los que están en verde y sin conflicto. Para cada PR en rojo: lee el log del CI (gh run view --log-failed), distingue si el rojo es propio, ajeno o flaky (rojos-pr.jsonl con python3 ~/.claude/scripts/rojos_pr.py leer te ayuda); si es la misma falla que ya tiene la base, haz merge de origin/2.4 en la rama del PR (el vigía no lo hace por sí solo en un PR rojo), arregla lo que sea real en la propia rama del PR y vuelve a empujar. Si choca en código, resuélvelo conservando la intención de los dos lados y corre las pruebas filtradas de lo tocado. Si choca solo en índices o cobertura de QA, resuélvelo con el método nuevo de pr-sin-trabas (fragmentos) si ya entró.
3. ESPERA de verdad: después de cada empuje, gh pr checks <n> -R jur211296/Yala --watch (o un bucle con sleep de 120 s) hasta verde y hasta que el PR figure MERGED. Si el auto-merge no se dispara con todo verde, mergéalo con gh pr merge <n> --merge --auto, o sin --auto si ya está limpio y permitido. Cada vez que un merge mueva origin/2.4, re-mira los demás: pueden volver a chocar y toca repetir. Un PR a la vez en lo que choque entre sí; en paralelo lo que no.
4. Topes razonables, sin rendirse pronto: por PR, hasta 3 rondas de arreglo reales; 90 min sin avance (nada cambia: ni CI ni merge) para un solo PR es el límite para marcarlo atascado; tope total de la fase A, 6 h. Si un PR de verdad no se puede salvar (un fallo real que pide una decisión de producto o de diseño, no un rojo ajeno o flaky), no lo fuerces: déjalo con su motivo exacto, abre card «Espera decisión» para Jürgen con lenguaje de usuario (tablero mover <card> --a decision …), y sigue con lo demás. Eso es el último recurso; la regla es mergear todo.
5. Cierre de la fase A: gh pr list --state open --base 2.4 solo puede traer PR de solo documentos que no importan o los que dejaste atascados con su motivo. Anota el commit de origin/2.4 con todo adentro: es el que se barre.

### Fase B · Barrido QA sobre origin/2.4 con todo adentro
Usa la skill /barrido-qa. Trabaja sobre origin/2.4 en tu worktree (no hagas checkout en ~/Yala). Anota el commit exacto que mides: la subida lo usa. Si durante la fase B entra otro PR a 2.4, vuelve a medir lo que cambió.
1. Orden de pruebas (regla de Jürgen): primero todo lo que se pueda en Yala Dev (staging) y en simulador; luego lo de un solo dispositivo con TestFlight en el iPhone 14 de QA; al final dos dispositivos.
2. Recorrido en Yala Dev y simulador, con datos realistas, iPhone chico y grande, claro y oscuro, es-419, en, pt-BR y ja en lo que cambió, y texto grande (XXL) en lo nuevo. Cubre:
   - La mascota Yala IA en los 11 lugares acordados: Bienvenida, Primeros pasos y primer registro; permiso de avisos y cabecera de tutoriales; Grupos (empezar, invitar, saldos y cuentas claras); Live Activities junto al logo y la isla expandida; Bandeja (encabezado compacto, aviso de Yala IA y el ícono de ayuda del título); íconos de ayuda en Panel, Planificación, Reportes y formularios; Chat (avatar junto a la burbuja, píldoras bajo el saludo y la oreja al dictar); pantallas vacías, carga lenta, errores y el interruptor en Ajustes > Yala IA; presupuestos, estadísticas, hitos y Yala Pro; íconos de ayuda en Ajustes, Grupos y el resto de pantallas. Que no tape nada, no se corte, respete Reducir movimiento. Si falta alguno de los 11, es hallazgo grave.
   - La Bandeja: rediseño compacto, chip «Avisos», Pendientes sin duplicados, «te pagó», avisos de grupo, el aviso que abre la Bandeja con la fila resaltada (#1498) y guardar un movimiento como transferencia (#1486).
   - Monto: el cursor solo se mueve cuando se pide, sin perder teclas, en todas las pantallas con monto (incluidas las tocadas por monto-cursor parte 1 y 2 y #1519). iPad: lo que tocaron #1519 y el lote de iPad.
   - Lo demás que entró: Volver a Pro y oferta (#1510), grupos: buscar gastos e invitar por correo, opción B (#1511), vuelta a iCloud de una cuenta migrada y cierre privado (#1513 y la sesión cierre-privado), el CI nuevo (#1514), el pulido chico de planificación y cuenta.
   - Regresión corta de lo que sigue funcionando: entrada, Panel, Registros, Presupuestos, Pagos planificados, Planificación, Ajustes, importar y exportar, vaciar datos, volver del fondo. Lo que una prueba automática en verde cubre no se repite a mano, pero se mira una vez.
3. Pruebas automáticas: la suite completa UNA sola vez sobre el commit medido (compilar una vez con build-for-testing y correr con test-without-building; qa/scripts/pruebas-rapidas.sh si existe), y las pruebas de interfaz de lo nuevo, con el tope de pruebas de interfaz que te añada el sistema. Una prueba que falla 2 veces por timeout se anota como inestable y se sigue.
4. iPhone 14 con TestFlight (segundo bloque): comprueba en solo lectura qué versión y build trae instaladas (no actualices nada). Lo que esa build no traiga no se prueba ahí. Dos dispositivos (último bloque): cuentas de staging, Compartido y grupos (solo staging). Lo que no se pueda reproducir queda para Jürgen con un guion de 3 a 5 pasos.
5. Cards «in qa» de 2.4 que puedas probar tú: con evidencia, coméntalas. Candado del iPhone 14: python3 ~/.claude/hooks/candado_dispositivo.py estado.
6. Ante un fallo grave, mídelo antes de decidir contra la versión publicada (averigua cuál con asc) y contra la build 4 de 2.4. Anota si viene de antes o entra con qué PR.
7. ARREGLOS: aquí, a diferencia de otros barridos, TODO lo que salga y se pueda arreglar se arregla en esta sesión (el build 5 debe salir sano). Va en el PR del barrido con su prueba filtrada y la lista de archivos tocados en el cuerpo del PR; si es grande (más de unos 5 archivos o 150 líneas, servidor o esquema), arréglalo en un PR aparte contra 2.4 con su propio nombre y espéralo igual que los de la fase A. Lo que no se pueda arreglar (decisión de producto, despliegue de Dan, esquema de iCloud de producción) va como card propia (tablero crear --proyecto Yala --version 2.4 --cierre cierra-sola --relacionada-con YAL-524 --agente frank) con su gravedad y la nota de si frena la subida.
8. Después de cualquier arreglo, vuelve a probar esa área y deja de nuevo origin/2.4 en verde: espera el CI del PR del barrido y su merge, igual que en la fase A.
9. Informe en docs/qa/barrido-2-4-build-5/informe.md con el commit medido, la tabla de los PR de 2.4 (número, título, estado final, commit de merge) y la línea explícita: «La subida puede seguir: sí/no, porque…». Si hay BLOQUEANTE: o un hallazgo grave sin resolver que viene de 2.4, «no». Un despliegue pendiente de Dan no es «no» por sí solo: lo mide la subida. Un solo ticket de hallazgos en tickets/backlog/2026-12-16-barrido-qa-2-4-build-5-hallazgos.md y la nota en tickets/done/2026-12-16-barrido-qa-2-4-build-5-hecho.md. Si un flujo determinista nuevo merece fijarse, una prueba en YalaUITests/BarridoQA24/Build5/; si no, la carpeta no se crea y lo dices.

## Cómo se sabe que está bien
- gh pr list --state open --base 2.4 no trae PR de código sin mergear (salvo los atascados con motivo y card «Espera decisión»), y el PR de este barrido está MERGEADO en origin/2.4 (no solo en auto-merge).
- Informe con commit medido, tabla de PR, ticket de hallazgos, artifact visual, la línea «La subida puede seguir: sí/no» y cero datos PRUEBA- en la cuenta real al cerrar.

## Qué NO hay que tocar
- Fuera de toca: solo lo que haga falta para destrabar un PR (su propia rama, con un commit en esa rama, nunca un force-push que pierda commits ajenos) y los arreglos del punto de QA; cada ampliación puntual va anotada en el cierre y en el cuerpo del PR.
- Datos reales de Jürgen: no se tocan. Nada en el esquema de iCloud de producción (el esquema va solo a Development; un despliegue a producción solo lo hace Dan con autorización). No despliegues gateway, web, conector ni Supabase.
- Gasto: nada fuera del plan de Claude. Ni API de pago ni créditos de uso aparte del plan, ni /eval-builder, ni ninguna herramienta que cobre aparte. Si un menú de sesión puede gastar dinero, no elijas la recomendada: elige no gastar y anótalo en «Decidido sin consultar».
- iPhone 14 de QA (cuenta real de Jürgen con TestFlight): no modificar datos existentes; datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar (la lista de lo creado y borrado va en el cierre); nada en Compartido ni en grupos; no cerrar sesión, no forzar restaurar, no desinstalar, reinstalar ni actualizar TestFlight; no conectar ni desconectar integraciones reales; ningún pago real.
- Nunca instales un build Debug sobre el Yala de TestFlight del iPhone 14: solo Debug-Dev. Nunca uses el iPhone 18 Pro Max personal de Jürgen.
- Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Nunca declares ni toques Yala/, YalaTests/, YalaUITests/ ni tickets/ enteros.

## Pruebas y dispositivos
- La máquina la asigna el coordinador (pruebas pesadas: prefiere la Max). Pipeline serial: xcodebuild build-for-testing -jobs 2 sin simulador encendido, con el simulador por su id y -derivedDataPath propio; enciende, corre cada tanda con test-without-building -only-testing:… y apaga. Recompila solo si cambia el código.
- Permiso explícito para un segundo simulador (tope 2 en la Max, 1 en la Mini) o para el iPhone 14 de QA por DeviceMCP, solo con Debug-Dev y con las reglas de arriba. Si el iPhone 14 está ocupado, sigue con otra cosa; no reintentes en bucle.
- Al arrancar y al cerrar: apaga y borra los simuladores usados, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.

## Entrega
- Artifact visual de Claude (no Markdown, PDF ni texto plano) con la tabla de PR y su estado final, lo probado por área (mascota en sus 11 lugares con captura), hallazgos con gravedad, qué se arregló, cards creadas y lo que queda para Jürgen. El cierre lo enlaza.
- Tickets: el de hallazgos en backlog y la nota en done, con card YAL-524, https://linear.app/yala-pe/issue/YAL-524.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción más robusta y lo anotas. Ninguna sesión inventa diseño.
- Si algo de este encargo contradice un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- Un solo rebase final sobre origin/2.4 antes de abrir el PR del barrido, y toma el turno de merge con turno_merge.py. A diferencia de otros encargos, aquí SÍ esperas el CI y el merge (ver la excepción de arriba). El cierre se da cuando el PR del barrido figura MERGED.
- Commits y PR sin firma de IA. PR a la rama 2.4.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole, y avisa en el cierre qué PR siguen abiertos.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los .ckdb sin commitear de ~/Yala.
- Termina con /cerrar-total.

---

## Paso 0 (decidido al arrancar, 00:50 Lima)

- **Cómo se mergean los 15 PR:** todos caen por la misma falla ya arreglada en la base (el tope de tiempo del lote L30, #1520), por el voseo de la web (#1517) o por el tope de 40 min de un runner lento. Ninguno trae un rojo propio. Relanzar 15 CI enteros son ~35 h de runner con 5 máquinas, y la nocturna ocupa 4. Se arma UNA rama de integración (`integracion/2-4-build-5`) que mergea las puntas de los 15 PR sin reescribirlas, se prueba entera en la Max y va por un PR con su CI normal. Al entrar, GitHub marca los 15 como MERGED. No se salta ningún check.
- Los conflictos se resuelven en el commit de merge, conservando la intención de los dos lados.
- La nocturna no se cancela. El CI suelto de los PR que la integración contiene sí, porque prueba lo mismo dos veces.
- `pruebas-ui`: tope de 30 min de interfaz en la sesión.
