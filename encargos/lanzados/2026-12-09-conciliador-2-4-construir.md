Yala
# Conciliador 2.4: subir el estado de cuenta del mes y registrar lo que falta para cuadrar con el banco
---
toca: Yala/App/Logic/Conciliador/, Yala/App/Views/Accounts/Conciliador/, Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift, Yala/App/Views/Panel/AccountCardView.swift, Yala/App/Services/FeatureGateService.swift, Yala/App/Services/MerchantMemoryService.swift, Yala/Models/DraftSourceType.swift, Yala/App/Logic/InboxDraftSourceName.swift, Yala/App/Logic/Importar24/EstadoDeCuentaLector.swift, Yala/Resources/*.lproj/Localizable.strings, YalaTests/Conciliador/, YalaUITests/Conciliador/, capturas/2026-12-09-conciliador-2-4/, tickets/backlog/2026-12-07-maquetas-conciliador-2-4.md, tickets/done/2026-12-07-maquetas-conciliador-2-4.md
esfuerzo: high
cierre: cierra-sola
card: tablero-conciliador-2-4-construir-el-diseno-eleg-6c62
---

Construcción de 2.4 (un PR). Jürgen eligió el 2026-12-09 (t2330u, «Sobre la conciliación, todo lo recomendado») **todo lo recomendado** en las maquetas del conciliador: resultado **A1**, entrada desde la **hoja de la cuenta**, **P2** (sin Pro, la primera conciliación es gratis) y **registrar directo**.

Cards: `tablero-conciliador-2-4-construir-el-diseno-eleg-6c62` (construir) y `tablero-conciliador-automatico-de-estados-de-cue-shgd` (diseño, de jurgen). Enlaza el PR en las dos.

## Qué construir
El ticket `tickets/backlog/2026-12-07-maquetas-conciliador-2-4.md` (en `origin/2.4`) ya describe exactamente la recomendación: «Qué cambia para la persona», «Qué se toca», los 8 criterios de aceptación y las pruebas previstas. **Constrúyelo tal cual.** Maquetas: https://claude.ai/artifact/YAjg7qtfXsTWNqrtuyKEY8 (fuente `docs/propuestas/conciliador-2-4/index.html`, PR #1383). Quita del ticket la línea «Espera la elección de Jürgen» y anota la decisión citada abajo.

## Ajustes al ticket (lo que cambió desde el 8-dic)
- **Lectura del PDF:** desde el 2026-12-08 existe `EstadoDeCuentaLector` (`Yala/App/Logic/Importar24/`), que lee el PDF entero y usa `PDFPageImport.inheritingDocumentCurrency` para heredar la divisa entre páginas. **Reúsalo** para el conciliador en vez de leer página a página; así no depende del ticket `pdf-statement-pages-without-currency-pick-no-account` (ese ticket sigue para la hoja de la foto de siempre y no es de este encargo). Si necesitas exponer algo de `EstadoDeCuentaLector`, cámbialo sin romper «Empieza con tu último mes».
- **Gateway:** si hiciera falta otra instrucción del servidor para leer un extracto entero, no la despliegues: déjala escrita como propuesta en el cierre para Dan y sigue con la lectura que ya existe.
- **Ajuste final del saldo:** `InitialBalanceService` está en `Yala/Services/InitialBalanceService.swift` (fuera del `toca:`); úsalo sin modificarlo. Si necesitas cambiarlo, `BLOQUEANTE:`.
- **Borradores:** «A la Bandeja» crea borradores con un origen propio (`DraftSourceType` + su nombre en `InboxDraftSourceName`); reusa el servicio de borradores que ya existe sin modificarlo.
- **Filas de «Esto leí»:** si hace falta extraer un componente común de `Views/Image/`, eso queda fuera del `toca:`: primero intenta componer sin tocarlo; si es imprescindible, `BLOQUEANTE:` con el archivo.

## Qué NO hay que tocar
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan. Sin migraciones.
- La bienvenida y «Empieza con tu último mes» deben seguir igual.
- Varios meses a la vez y tarjetas de crédito con ciclo de facturación: fuera.
- Nunca un estado de cuenta real: solo PDF inventados.

## Cómo se sabe que está bien
- Los 8 criterios de aceptación del ticket, con sus pruebas: unit del motor con tabla de casos en `YalaTests/Conciliador/` (cada prueba nueva con su mutante en rojo) y XCUITest con un extracto sembrado por argumento `-uitest-*` (sin IA) en `YalaUITests/Conciliador/`.
- Capturas en `capturas/2026-12-09-conciliador-2-4/`: entrada en la hoja, carga, lectura, resultado, barra de saldo «Cuadra» y «A S/ Z», cierre, los 4 estados raros, la oferta Pro en la segunda conciliación, claro, oscuro y AX5, junto a la maqueta.
- Device-QA en el iPhone 14 con un PDF inventado, de punta a punta (ver reglas del iPhone abajo).
- El ticket pasa de `tickets/backlog/` a `tickets/done/` al cerrar, con la card enlazada.
- Corre `YalaTests` entera una sola vez al final.

## Decisión citada
Jürgen, 2026-12-09, t2330u: «Sobre la conciliación, todo lo recomendado», sobre las maquetas del conciliador 2.4 (A1, hoja de la cuenta, P2 primera gratis, registrar directo).

## Presupuesto de pruebas de interfaz
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance; nada de bucles de 10 min ni comandos que queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

## Reglas
- Antes de empezar: mira en `git log origin/2.4`, en los PR mergeados recientes y en las cards de done o in qa si algo de esto ya está hecho. Si lo está, no lo repitas: enlaza el PR en la card y anótalo en el cierre.
- Trabaja en un worktree propio desde `origin/2.4` (ver `ramas-base.conf`: Yala → 2.4) y abre el PR contra `2.4`. Rebasa una sola vez sobre `origin/2.4` justo antes de abrir el PR; nunca esperes el CI ni el merge de otro PR. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI: no esperes el merge ni te quedes a arreglar el CI (si el PR queda en rojo, lo toma el destrabe nocturno). Toma el turno de merge con `turno_merge.py`. Commits y PR van sin firma de IA.
- Pipeline serial: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, probar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Simuladores: en la Mini, 1 como mucho; en la Max, hasta 2 (tienes permiso para un segundo simulador allí). Al cerrar, apaga y borra los simuladores que usaste.
- Tienes permiso para el iPhone 14 de QA por DeviceMCP (candado de flota: si está ocupado, sigue con el simulador). El iPhone 14 tiene la cuenta REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; los datos de prueba se llaman `PRUEBA-…`, se borran antes de cerrar y se listan en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices; no conectes ni desconectes integraciones reales; ningún pago real (la oferta Pro se mira, no se compra). Las pruebas para el simulador apuntan al simulador, nunca al iPhone 14 por error.
- El iPhone personal de Jürgen (iPhone 18 Pro Max) no se usa nunca.
- Pruebas en Yala Dev, solo con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es.
- REGLA PREGUNTAR, NO SALTAR: no te saltes pasos ni inventes credenciales, permisos o decisiones de seguridad. Lo menor y reversible lo decides tú y lo anotas. Lo que sea diseño de UI o de producto sin decisión de Jürgen no se inventa: se deja como propuesta con opciones en el cierre.
- Pruebas nuevas en su propia subcarpeta (la del `toca:`), cada una comprobada con su mutante.
- Textos nuevos en los 16 idiomas, en español neutro latinoamericano el de `es-419`. Fechas: el mes es un intervalo que cierra en 23:59:59 (regla de fechas del `CLAUDE.md`).
- Tickets por archivo. Cada ticket nuevo que abras lleva su card en el tablero, enlazada.
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario y en español neutro latinoamericano, con capturas junto a la maqueta. Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.
- El cierre lleva las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Nadie va a contestar preguntas durante la sesión (Jürgen no puede): ante una duda o un menú, elige la opción recomendada, sigue y anótalo en «Decidido sin consultar».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo (bypass), modo nocturno)

1. **Oferta Pro de la segunda conciliación**: sin `ProFeature` nuevo. Añadirlo obliga a meter una fila en la tabla de la oferta Pro y a tocar un test exhaustivo de `OfertaProBeneficios` (diseño de producto y fuera del toca). Se usa la hoja de siempre (`UpgradePromptSheet`, puerta `.imageInput`, la misma de la foto) con un `ProGatePreview.conciliador` que pone el título, el texto y el icono de la maqueta. Fuera del toca: `UpgradePromptSheet.swift`, unas líneas. Alternativa para Jürgen: puerta Pro propia con su fila en «Qué incluye Yala Pro».
2. **Origen «Estado de cuenta» en la Bandeja**: `DraftSourceType.bankStatement`. Su `switch` exhaustivo obliga a una línea en `InboxMatchLogic.swift`, `InboxDraftRowView.swift` e `InboxDraft.swift` (icono, color y «sin fuente de aviso»), fuera del toca.
3. **Emparejar**: mismo monto ±0,01 y Yala entre 2 días antes y 1 después del banco; luego «monto distinto» con mismo signo, nombre parecido y la misma ventana. Ajustes de saldo fuera del emparejado, dentro del saldo.
4. **Filas en otra moneda o fuera del mes**: no se comparan; se cuentan en una nota.
5. **«Otra cuenta»**: se detecta solo por la moneda del documento frente a la de la cuenta (la lectura no devuelve el número de cuenta; leerlo es una propuesta de gateway para Dan).
6. **Página ilegible**: «Leer otra vez la página N» vuelve a leer la que falló (no pide subir el archivo de nuevo) y «Seguir con lo leído».
7. **La fila de entrada** no sale en cuentas de sistema ni en tarjetas de crédito (el ciclo de facturación queda fuera).
8. **Regalo P2**: clave propia; se gasta si la lectura dio algo; durante la lectura se abre el cupo de prueba de la foto, como «Empieza con tu último mes».
9. **Ajuste final**: «Ajustar X» con `InitialBalanceService.createAdjustment` fechado el último día del mes, solo si nada fue a la Bandeja.
10. **Fotos o capturas**: hasta 10 imágenes por tanda, por el mismo lector.
11. **La cuenta es fija en la pantalla de inicio**: se concilia la cuenta de la hoja desde la que se entra; sin «Cambiar» (la maqueta lo dibujaba). Cambiar de cuenta es cerrar y abrir otra hoja.
12. **«Ver noviembre en Registros» → «Listo»** en la pantalla final: abrir Registros filtrado desde una hoja de la cuenta exige tocar la navegación de la shell, fuera del toca.
13. **`ComerciosEnComunTipo.swift`**, una línea fuera del toca: su `switch` exhaustivo exigía `.bankStatement`; se pone con los orígenes que no aportan comercios en común (no viene de un aviso de banco). Misma clase que la decisión 2.
14. **Ámbar de texto propio** (`Color.conciliadorAmbarTexto`, #B45309 / #FBBF24): el DS no tiene un ámbar que pase AA como texto; el relleno de «A S/ X» sigue siendo `essentialNeed` con texto negro.
15. **La semilla de XCUITest se siembra desde `AccountCardView`** (`.task`, solo DEBUG y solo con `-uitest-conciliador`): es el punto del toca que existe cuando el Panel ya tiene contexto.
16. **«Vacío» con movimientos sin categoría: el botón principal pasa a «Elegir categorías» y abre la lista** (la misma del resultado, donde se elige). La maqueta pone «Registrar los N», pero un ingreso nunca trae categoría y en «vacío» no hay filas donde elegirla: el botón quedaba apagado sin salida. Visto en las capturas; prueba unitaria, mutante y XCUITest.
17. **Con texto de accesibilidad (AX1-AX5), la barra del saldo va al final de la lista** y sus dos botones se apilan; el importe de cada fila baja bajo el nombre y la insignia de la fila de entrada baja bajo el título. Fija, en AX5 tapaba la lista entera. Mismo criterio que `ReturnToICloudSheet` (`footerScrollsWithContent`). A tamaño normal, píxel a píxel igual (medido).
18. **El botón «Moverlo a …» de «Solo en Yala» va bajo el nombre, a todo el ancho**: junto al importe se cortaba («A PRUEB…», visto en el iPhone 14) y no se veía a qué cuenta iba el registro.
