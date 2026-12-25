---
card: YAL-102
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-25
pruebas-pesadas: si
toca: Yala/Utils/TransactionCSVImportService.swift, Yala/Services/TransactionService.swift, Yala/App/Logic/Importar24/Importar24Guardado.swift, Yala/App/ViewModels/ImportIntroViewModel.swift, YalaTests/ImportarSinPararLaPantalla/, tickets/done/importar-10000-sin-parar-pantalla.md
---
# Importar 10.000 filas sin dejar la pantalla quieta

## Contexto

Escrito: 2026-12-25. Jürgen aprobó el 25-dic (t2575u) mover el backlog de producto de 2.4: a la cola directo lo ya decidido. YAL-102 es rendimiento, sin decisión visual.

Ticket `tickets/backlog/import-of-ten-thousand-rows-still-blocks-the-main-thread.md`. El lote L30 (#1509, 16-dic) bajó «Importar» con 10.000 filas de 10,5 s a 2,6 s de pantalla quieta (con 3.000, 0,9 s), poniendo cuenta, categoría, subcategoría y etiquetas de una vez (`RelacionesEnLote`). Lo que queda es la lectura y validación de las filas y el guardado único (~1 s), en el hilo principal. No se partió en tandas a propósito: el `rollback()` de un fallo solo puede llevarse lo del import si nadie más escribe en medio, y un guardado ajeno a mitad (el motor de la nube guarda sus páginas) dejaría medio import guardado. Partirlo exige un contexto propio para el import.

El título de la card dice «~10 s» porque es anterior a L30; hoy son unos 2,6 s. Mide primero el valor actual.

## Qué se pide

1. Mide en el simulador, y en el iPhone 14 de QA si está libre, cuánto deja quieta la pantalla «Importar» con 10.000 y con 3.000 filas, y en qué se va ese tiempo (lectura, validación, inserción, guardado).
2. Haz que la pantalla siga respondiendo durante la importación: la lectura y validación fuera del hilo principal, y la inserción y el guardado en un contexto propio del import que guarde una sola vez, de modo que un fallo deshaga todo lo del import y nada más, aunque la nube guarde en medio. Mantén el resultado idéntico: mismas filas, duplicados, cuentas, categorías, etiquetas y transferencias, y el mismo deshacer de la importación (`ImportUndoService`).
3. Si durante la importación hace falta, muestra que está trabajando; no cambies el diseño de la pantalla de importar.
4. Si al medir resulta que lo que queda ya no se nota o que el arreglo pone en riesgo el todo o nada, no fuerces el cambio: deja la medición y el motivo en el cierre.

El `toca:` nombra los archivos probables; confirma en el código dónde vive cada paso. Pruebas nuevas en `YalaTests/ImportarSinPararLaPantalla/`. Nota en `tickets/done/importar-10000-sin-parar-pantalla.md`; mueve allí el ticket de backlog si queda resuelto.

## Qué NO hay que tocar

- El formato de los archivos importados, las reglas de duplicados y el resultado de la importación.
- El motor de la nube y el modelo de datos.
- `gateway/`, `webapp/`, `Web/`. No despliegues nada ni subas a TestFlight.

## Cómo se sabe que está bien

- Con 10.000 filas, la pantalla responde durante «Importar» (el hilo principal no queda bloqueado más de 100 ms seguidos), medido antes y después.
- Un fallo a mitad no deja nada del import guardado, aunque otro contexto guarde en medio; una prueba lo fija.
- El resultado de importar y su deshacer son los mismos que antes; las pruebas de importación existentes siguen en verde.
- PR a `2.4` en auto-merge, con la medición en la card YAL-102.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que cada punto sigue vigente; si alguno ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- La sesión arranca ya sobre `origin/2.4`, sin esperar el CI ni el merge de otro PR; justo antes de abrir tu PR, `git fetch` + un solo rebase sobre `origin/2.4`, y build/simulador una vez después. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros. El catálogo de textos (`Yala/Resources`) no se reserva: textos nuevos en su bloque, en los 16 idiomas.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en la sesión (semi, sin nadie delante): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Fuera del hilo principal de verdad, o por tramos en él?** → Fuera: validar, crear y guardar van en una tarea aparte con un contexto propio del import, que guarda una vez.
Por qué: los `@Model` de Yala no están atados al hilo principal (medido con el compilador, con un control que sí avisa), y el guardado de 10.000 filas no se puede partir. Alternativa descartada: tramos con cesión en el hilo principal; poner la cuenta a las 10.000 filas y el guardado siguen siendo de una pieza.

**D2 · ¿Quién convierte las divisas?** → El conversor de siempre, en el hilo principal y por tramos: la tarea pide las conversiones por valor y recibe los importes.
Por qué: su memoria de tasas vive en el hilo principal y una segunda copia de la escalera de tasas acabaría divergiendo. Alternativa descartada: hacer el conversor seguro entre hilos; toca toda la app por una pantalla.

**D3 · ¿Una segunda implementación del import?** → No: las mismas piezas (validar, crear, repasar saldos iniciales) sirven a las dos entradas. La de siempre, sobre un contexto que da el llamador, se queda para la vista previa y las pruebas que ya existen.
Por qué: «resultado idéntico» se sostiene si solo hay un sitio que decide. Una prueba compara las dos.

**D4 · ¿También la vista previa?** → Sí, y también las dos piezas de «Importa tu último mes» (leer la tabla y guardarla).
Por qué: es donde se lee el archivo y se valida por primera vez, con la misma espera. No cambia ninguna pantalla.

**D5 · ¿Qué puede hacer la persona mientras importa?** → Verlo. El botón ya dice «Importando» y los controles ya se apagan; se añade que la hoja no se cierre deslizando hasta terminar.
Por qué: antes el hilo parado impedía cerrarla; ahora habría que contar con ello, y el resultado sale por esa hoja.

**D6 · ¿Y si la persona sale de la app a mitad?** → Se pide permiso de segundo plano a iOS mientras dura; si iOS la cierra igual, no queda nada a medias, porque solo hay un guardado.

**D7 · Tamaño** → Cabe en un PR. Más archivos que los del `toca:` (vista previa, saldo inicial, hoja de importar y los ayudantes que dejan de estar atados al hilo principal), sin choque con ningún PR abierto.

**Decisiones de Jürgen del 25-dic recogidas aquí:** YAL-124 (movimiento borrado en un segundo teléfono sin identidad de la nube) → opción B, se deja como está y se cierra. YAL-15 y `groups-reassociation-does-not-restore-the-bridge-link` → opción C, los dos se quedan como están, sin cambio en iCloud ni código, y se cierran.
