Yala
# Lote L30 · Miles de registros sin congelar: editar, deshacer, borrar e importar 10 000 filas sin parar la pantalla
---
toca: Yala/App/ViewModels/RecordsViewModel.swift, Yala/Services/TransactionService.swift, Yala/Services/ImportUndoService.swift, Yala/App/Views/Import/, YalaTests/LoteL30MilesDeRegistros/, tickets/backlog/2026-12-15-lote-l30-miles-de-registros-sin-congelar.md, tickets/done/2026-12-15-lote-l30-miles-de-registros-sin-congelar.md
cierre: cierra-sola
esfuerzo: high
card: YAL-112
escrito: 2026-12-15
pruebas-ui: no
---

Escrito el 15-dic 2026 (Lima), en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó encolarlo el 15-dic a las 16:16 (en chat: «mete un barrido, luego un testflight y luego encola todos los lotes ya armados y todos los bugs sueltos medios»). Es el lote L30 del roadmap de 2.4 (puesto 38). card YAL-112, https://linear.app/yala-pe/issue/YAL-112. Unas 2 h.

## Contexto
Tres cards: YAL-92 (editar o deshacer 3 000 registros en lote tarda ~5 s en simulador y bloquea la pantalla), YAL-38 (borrar miles de registros tarda más que lineal: deshacer 3 000 → 5,6 s) y YAL-102 (importar 10 000 filas sigue parando la pantalla ~10 s). Lee cada card con `tablero ver <card>` y su ticket si lo nombra (YAL-92, YAL-38, YAL-102), y mide primero en origin/2.4 que el problema siga: si una ya no pasa, no la toques y dilo en el cierre con la evidencia.

Revisado el 15-dic: ninguna está hecha. El PR #1472 (lote L20, importar y exportar) cambió la vista previa de importar: parte de lo que hay hoy.

## Qué se pide
1. Medir antes, con una semilla de 3 000 y 10 000 registros: tiempo y si la pantalla se congela (hilo principal bloqueado más de 100 ms).
2. Llevar el trabajo pesado fuera del hilo principal y en lotes (guardar por tandas, sin recorridos cuadráticos), con progreso visible donde ya hay uno; sin cambiar lo que hace cada acción.
3. Deshacer sigue funcionando completo tras editar, borrar e importar en lote.
4. Pruebas nuevas en `YalaTests/LoteL30MilesDeRegistros/`: tiempos con tope (no frágiles) y que deshacer deja todo como estaba.

## Cómo se sabe que está bien
- Tabla en el artifact: editar, deshacer, borrar e importar con 3 000 y 10 000, antes y después, y el bloqueo del hilo principal.
- Pruebas nuevas en verde y la suite completa una vez antes del PR.
- Cada card cerrada con `Part of` en el PR.

## Qué NO hay que tocar
- La sincronización con la nube y el esquema de datos (@Model): si el arreglo exigiera cambiar el esquema, no lo hagas: propuesta en el artifact.
- La Bandeja y `NewTransactionViewModel.swift` (otra sesión).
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
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con la tabla de tiempos antes y después y una captura o video corto de la pantalla que ya no se congela. El cierre lo enlaza.
- Al empezar, crea `tickets/backlog/2026-12-15-lote-l30-miles-de-registros-sin-congelar.md` (card YAL-112, https://linear.app/yala-pe/issue/YAL-112); al cerrar, pásalo a `tickets/done/2026-12-15-lote-l30-miles-de-registros-sin-congelar.md` con su nota (qué se hizo, capturas, «Decidido sin consultar»).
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

## Paso 0 — decisiones (resueltas en autónomo, bypass, nocturno)

1. **¿Medir en el simulador o en el iPhone 14?** Simulador, con una prueba de medición gateada (`YALA_MEDIR_L30=1`) y el
   hilo principal medido con un reloj que late cada 5 ms en el main actor: el hueco más largo entre latidos es el
   bloqueo. El iPhone 14 queda como device-QA en el ticket (no bloquea el merge). Motivo: el encargo pide la tabla antes
   y después con 3.000 y 10.000, y eso se repite igual en el simulador.
2. **¿Fuera del hilo principal = otro contexto (`@ModelActor`)?** No. Los ViewModels y servicios trabajan sobre el
   `mainContext` y el deshacer de la importación depende de que nadie escriba en medio (`rollback`). Se hace **por
   tandas en el hilo principal cediéndolo entre tandas** (`Task.yield`), el molde que ya usa `undoInBatches`, y se ataca
   la causa del coste (recorridos cuadráticos al mantener las relaciones inversas a-muchos). Un contexto aparte toca
   el patrón de guardado con la nube: fuera del encargo.
3. **Esquema.** No se toca ningún `@Model`. Si la causa exigiera cambiarlo, va como propuesta en el artifact.
4. **Qué hace cada acción no cambia**: el mismo resultado en la base, el mismo aviso con «Deshacer», todo o nada en la
   edición (si una tanda falla, se deshace lo hecho). Las pruebas lo fijan comparando el estado antes y después.
5. **Progreso visible**: solo donde ya hay uno (deshacer importación). No se inventa UI nueva.
6. **Si una card ya no se reproduce en origin/2.4**: no se toca y se dice con la medida.
7. **Ampliaciones fuera del `toca:`**: `Yala/Utils/TransactionCSVImportService.swift` (el import vive ahí, no en
   `Yala/Services/`) y `Yala/App/Services/RecordBulkEditUndo.swift` (el deshacer de la edición), solo si la medida
   señala ahí el coste. Se anotan en el PR.
