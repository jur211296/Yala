Yala
# Cuotas: «Editar cuotas» de una compra en curso conserva la primera cuota
card: YAL-389
toca: Yala/App/Logic/Cuotas24/CompraEnCuotasLogic.swift, Yala/App/Logic/Cuotas24/CompraEnCuotasService.swift, Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift, YalaTests/Cuotas24/EditarConservaPrimeraCuota/, tickets/done/2026-12-12-cuotas-editar-conserva-primera-cuota.md
cierre: cierra-sola
esfuerzo: high

## Contexto
Al abrir «Editar cuotas» de una compra que ya va por su cuota 2 o 3, el editor calcula la primera cuota desde HOY: `CompraEnCuotasEditorView.cargar()` saca la base con `primerPago(gracia: 0)`, que con `yaGuardada: true` pasa por `CompraEnCuotasLogic.primerPagoAlPasarACuotas(hoy: .now)`. Como la primera cuota guardada es anterior a esa base, `mesesDeGracia` queda en 0 (se recorta a 0…3) y `guardar()` escribe `primerPago(gracia: 0)` con `CompraEnCuotasService.aplicar`: aunque solo se cambie la TEA, la primera cuota pasa al pago del próximo corte y se corre todo el calendario de la compra. Se encontró leyendo el código en la sesión de la fila Cuotas y la primera cuota; no se reprodujo en el simulador.

El chip de cuotas del registro tiene el mismo patrón: al editar un gasto guardado, `NewTransactionView` carga `CompraEnCuotasService.elegidas(de:)` (gracia medida contra la base de hoy, recortada a 0) y al guardar `aplicar(.poner, yaGuardada: true)` → `escribir(...)` recalcula el primer pago desde hoy.

Pieza vecina en la cola: «Cuotas: pasar a cuotas una compra que ya iba en cuotas en el banco» (slug `cuotas-ya-iba-en-cuotas`). Entre otras cosas pide «al editar, cargar la base de lo guardado». Si su PR ya entró en origin/2.4, constrúyete encima y no rehagas nada: verifica con tus pruebas y cierra solo lo que falte. Si sigue abierto, lee su diff (`gh pr list --search cuotas-ya-iba-en-cuotas`) para no duplicar ni chocar, no lo esperes y rebasa una vez antes del PR.

## Qué se pide
1. Reproduce primero con una prueba unitaria que falle en origin/2.4: una compra con tarjeta (día de corte y de pago) de hace 2 meses, con su primera cuota ya guardada; editar solo la TEA (y, aparte, solo el número de cuotas) y guardar deja la misma primera cuota. Inyecta `hoy` y `calendar` (nada de `.now` en la lógica probada).
2. Arregla para que editar una compra ya en cuotas conserve la primera cuota guardada salvo que la persona la cambie a propósito en el selector. Recomendado: en modo editar, la base de los meses de gracia sale de lo guardado (o el selector ofrece la fecha guardada como opción elegida), no de hoy. «Pasar a cuotas» (modo convertir) y una compra nueva siguen como hoy.
3. Mismo arreglo en el camino del chip (`CompraEnCuotasService.elegidas(de:)` / `escribir(_:en:yaGuardada:)`): editar un gasto que ya tenía cuotas y cambiar solo la TEA o las cuotas no mueve la primera cuota. Resuélvelo dentro del servicio; si hace falta tocar `NewTransactionView.swift`, que sea una línea y anótalo en «Saltado o asumido sin preguntar».
4. Mutante: rompe a propósito el arreglo (vuelve a la base de hoy) y confirma que la prueba falla; deja constancia en la nota de cierre.
5. Nota de cierre en `tickets/done/2026-12-12-cuotas-editar-conserva-primera-cuota.md`, que enlaza la card.

## Qué NO hay que tocar
- El cálculo de una compra nueva (`primerPagoPorDefecto`) ni el de «Pasar a cuotas» (`primerPagoAlPasarACuotas`), salvo lo que pida el arreglo de editar.
- La pregunta «Ya iba en cuotas en el banco / La paso ahora», las cuotas con intereses, la tarjeta en tres partes y el saldo inicial: son otras piezas de la cola.
- Textos nuevos: no hacen falta; si alguno resulta imprescindible, va en los 16 idiomas.
- El modelo de datos y el esquema de iCloud.

## Cómo se sabe que está bien
- La prueba nueva en `YalaTests/Cuotas24/EditarConservaPrimeraCuota/` falla en origin/2.4 y pasa con el arreglo, y su mutante la hace fallar.
- Editar una compra en curso y guardar sin tocar la primera cuota deja la misma fecha, en el editor y en el chip.
- Siguen verdes `YalaTests/Cuotas24/CorteCuadra/`, `PrimeraCuotaCorte/`, `ChipRegistro/` y `CompraEnCuotasLogicTests`.

## Reglas
- Base origin/2.4. Compila una vez (`build-for-testing`) y corre solo los tests filtrados de lo tuyo sin recompilar; la suite de Cuotas24 una sola vez antes del PR.
- Simulador con Yala Dev (`test@yala-app.pe`; no pidas ni busques su contraseña). Permiso para un segundo simulador (tope 2 en la Max y 1 en la Mini) o para el iPhone 14 por DeviceMCP.
- iPhone 14 (es la cuenta real de Jürgen, con TestFlight): no modifiques datos existentes; datos de prueba solo como `PRUEBA-…` y bórralos antes de cerrar; nada en Compartido ni en grupos; no cierres sesión, no restaures y no desinstales, reinstales ni actualices TestFlight; no conectes ni desconectes integraciones; sin pagos reales. Si sale «el iPhone 14 está ocupado», sigue con el simulador. Nunca uses el iPhone 18 Pro Max personal de Jürgen.
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». No inventes accesos ni credenciales.
- Revisión con la checklist de confiabilidad (cálculos financieros).
- Commits y PR sin firma de IA. Rebasa una vez antes de abrir el PR, déjalo en auto-merge y cierra sin esperar el CI ni otros PR. `Part of YAL-389` en el cuerpo del PR.
- Al lanzar y al cerrar: borra el DerivedData de tu worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen; apaga y borra los simuladores que usaste. Sin preguntar.
- Entregable visual: artifact de Claude con capturas antes y después del editor de una compra en curso (la primera cuota antes y después de guardar) y el resultado de la prueba y su mutante. Nunca Markdown ni PDF como entregable.
- Si encuentras otro problema, crea una card nueva para cada ticket nuevo y anótala.
- Si pasas de 5 compactaciones, cierra con PR parcial y deja encargo de continuación.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

Medido antes de decidir: el PR vecino «Cuotas: pasar a cuotas una compra que ya iba en cuotas en el banco» (YAL-396) ya entró en origin/2.4 y arregló «Editar cuotas» del detalle con `CompraEnCuotasLogic.baseGuardada`; el chip de Nuevo registro quedó fuera (su H5, card YAL-411). Lo que falta es el chip, y dos huecos del editor.

1. **Dónde vive la base del chip.** → `CuotasElegidas` gana un campo opcional `base` (nil en compras nuevas). `elegidas(de:)` lo llena con `baseGuardada` (y la gracia sin tope de 3); `escribir(_:en:yaGuardada:)` con base calcula `primeraCuota(…base:)`. Así NewTransactionView no se toca. Alternativa descartada: guardar la fecha del primer pago en el struct (se rompería al cambiar la fecha de la compra en el formulario).
2. **El editor en modo previa (el chip abre el formulario).** → carga la base de `elegidas.base`, enseña la primera cuota sobre ella, quita el tope de 3 meses de gracia y la devuelve en `onListo`, para que confirmar sin tocar nada siga siendo «sin cambios».
3. **Tarjeta sin días de corte ni pago.** → `baseGuardada` ya no exige `corteDeLaCompraYaCerro` para leer la base desde la compra cuando lo guardado es anterior a lo de hoy: sin fechas, editar también movía la primera cuota. El editor usa la base cargada aunque no haga la pregunta «Ya iba / La paso ahora».
4. **Prueba que falla en 2.4.** → la del chip (el editor ya pasa en 2.4 por el PR vecino; se deja su prueba de ida y vuelta igual, y la de tarjeta sin fechas sí falla).
5. **Mutante.** → volver `escribir` a la base de hoy (ignorar `base`) y comprobar que caen las pruebas del chip.
6. Sin textos nuevos, sin tocar modelo ni esquema.
