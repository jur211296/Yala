Yala
# Dividir una boleta sin foto en el iPhone: elegir al entrar entre foto, dictar o escribir
---
card: YAL-942
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
depende: Yala/boleta-ia-dictado-y-descuento
toca: Yala/App/Views/DividirBoleta/DividirBoletaFlowView.swift, Yala/App/Views/DividirBoleta/DividirBoletaSteps.swift, Yala/App/Views/DividirBoleta/DividirBoletaModel.swift, Yala/App/Views/DividirBoleta/DividirBoletaLineaSheet.swift, Yala/App/Views/DividirBoleta/DividirBoletaDictation.swift, Yala/App/Views/DividirBoleta/DividirBoletaEntryButton.swift, Yala/App/Views/Image/ImageSelectionView.swift, Yala/App/Logic/DividirBoleta/DividirBoletaLogic.swift, Yala/Utils/L10n+BoletaSinFoto.swift, YalaTests/BoletaSinFotoIphone/, YalaUITests/BoletaSinFotoIphone/, tickets/backlog/2026-12-29-paridad-a-la-app-registros-2.md, tickets/backlog/2026-12-30-boleta-sin-foto-iphone.md, tickets/done/2026-12-30-boleta-sin-foto-iphone.md
---

## Contexto

Escrito el: 2026-12-30. Trabaja sobre `origin/2.4`; es para la versión 2.4 y el PR va a la rama `2.4`. Card YAL-942.

La auditoría de paridad entre el iPhone y Yala web encontró cosas que hoy solo se pueden hacer en la web. La sesión «Llevar al iPhone importar eligiendo columnas, y revisar la captura de la web» (card de origen, PR #1820) dejó cuatro propuestas de diseño en https://claude.ai/artifact/7aovhHYYKuUzvDG1bpucmz. El ticket `tickets/backlog/2026-12-29-paridad-a-la-app-registros-2.md` describe cada diferencia.

Jürgen eligió el 30-dic-2026 (decisión registrada 01MB4QSVY0VZXGY2SE67SBFPAB):

- **NUEVO-58 Dividir una boleta sin foto: opción A, elegir al entrar entre foto, dictar o escribir.** Los tres caminos llegan a la misma lista de líneas, que se corrige y se reparte.

Hoy en el iPhone: Dividir una boleta parte de una foto o archivo; a mano solo se escribe el total, que se reparte por igual (`Yala/App/Views/Image/ImageSelectionView.swift`, `Yala/App/Views/DividirBoleta/DividirBoletaModel.swift`). En la web se puede dictar la boleta entera o escribirla línea por línea, añadir líneas, corregir nombres e importes y elegir la moneda (`webapp/src/client/app/DividirBoleta.tsx`).

Esta sesión espera a «Boleta: la IA entiende nombres y productos del dictado, y descuento a toda la cuenta» (card de la boleta dictada y el descuento), que cambia `DividirBoletaLogic.swift`, `DividirBoletaModel.swift`, `DividirBoletaReviewStep.swift` y `DividirBoletaExtraSheet.swift`. Lee su PR y parte de lo que dejó: no deshagas el reconocimiento de nombres por la IA ni el descuento a toda la cuenta.

## Qué se pide

1. **Elegir al entrar.** Al entrar a Dividir una boleta (boleta libre, sin grupo), muestra tres opciones: **Foto**, **Dictar** y **Escribir**. Foto sigue el camino de hoy. Si se entra desde un lugar que ya trae una foto o un archivo compartido, sigue directo con la foto, como hoy.
2. **Dictar.** Abre la hoja de dictado que ya existe (`DividirBoletaDictation.swift`) para dictar la boleta entera: productos con sus precios. Lo dictado se convierte en líneas de la misma lista. Reutiliza la transcripción y la lectura que ya usa la boleta; no agregues llamadas extra a la IA si se puede evitar.
3. **Escribir.** Abre la misma lista de líneas vacía, con «Agregar línea». Cada línea tiene nombre e importe, se puede corregir y borrar. Se puede elegir la moneda, como en la web.
4. **Misma lista para los tres.** Foto, dictado y escritura llegan a la misma lista de líneas y a la misma revisión y reparto de hoy. «Agregar línea» sirve también para lo que la foto no leyó. El total se calcula con las líneas, y los céntimos cuadran.
5. **Grupos.** Si «Desde un recibo» de Grupos usa el mismo flujo, que las tres opciones funcionen igual ahí, salvo que algo propio de Grupos lo impida; en ese caso anótalo en el PR.
6. **Diseño y textos.** Usa Mobbin como referencia (detalle de pedido: nombre a la izquierda, precio a la derecha y total al cierre). Antes de diseñar, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Si no tienes el conector de Mobbin, usa sus páginas públicas. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas, en `DividirBoleta.strings` de cada idioma o en `Yala/Utils/L10n+BoletaSinFoto.swift`.

7. **Pruebas.** Nuevas en `YalaTests/BoletaSinFotoIphone/`: dictado convertido en líneas (nombre e importe), líneas escritas a mano con total correcto, agregar, corregir y borrar una línea, cambio de moneda, y que los tres caminos lleguen al mismo modelo de líneas. Interfaz en `YalaUITests/BoletaSinFotoIphone/`: al entrar se ven Foto, Dictar y Escribir; escribir dos líneas y llegar a repartir. Corre también las pruebas existentes de Dividir una boleta. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos. Deja capturas de antes y después en `capturas/boleta-sin-foto-iphone/`.

8. **Entrega.** Arranca ya sobre `origin/2.4` y trabaja en ella. No esperes el CI ni el merge de otros PR. Actualiza tu rama sobre la base una sola vez antes de abrir el PR. Anota en `tickets/backlog/2026-12-29-paridad-a-la-app-registros-2.md` lo hecho de NUEVO-58; ese ticket tiene además NUEVO-15, NUEVO-36 y NUEVO-49 en otras sesiones: muévelo a `tickets/done/` solo si las cuatro quedaron hechas. Deja tu nota en `tickets/done/2026-12-30-boleta-sin-foto-iphone.md`. Abre un solo PR hacia `2.4` con `Part of YAL-942` en el cuerpo y déjalo en integración automática. Commits y PR sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Si tocas `gateway/`, dilo en «Despliegue».

9. **Preguntar, no saltar.** Lo ya decidido por Jürgen se aplica sin volver a preguntar. Si algo no se puede hacer como se pide o hace falta una decisión de producto que no esté aquí, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación.

## Qué NO hay que tocar

- La web (`webapp/`), salvo leerla como referencia.
- Las opciones no elegidas: ni la lista vacía con micrófono detrás de «A mano», ni escribir la boleta en una frase.
- El reconocimiento de nombres por la IA, el descuento a toda la cuenta, el reparto «Entre todos» y el resto del cálculo de la boleta, salvo lo necesario para sumar las líneas.
- No despliegues nada ni apliques SQL. No uses datos reales de usuarios.

## Cómo se sabe que está bien

- Al entrar a Dividir una boleta se puede elegir Foto, Dictar o Escribir.
- Dictar la boleta entera o escribirla línea por línea arma la misma lista de líneas que la foto; se pueden agregar, corregir y borrar líneas y elegir la moneda, como en la web.
- La foto y lo que ya trae una foto compartida siguen igual.
- Lo que dejó la sesión de la boleta dictada y el descuento sigue funcionando.
- Las pruebas nuevas y las existentes de la boleta pasan, y el PR hacia `2.4` quedó abierto.

## Cierre

Cierra la card YAL-942 con `tablero cerrar --evidencia <carpeta>`, con el PR y las capturas. El resumen de cierre incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Di que no hay SQL ni despliegue, si es así. Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Deja el PR abierto con auto-merge y termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí. Añade `DividirBoletaReviewStep.swift` al `toca:`: ahí vive la lista, y sin ese fichero no hay «Agregar línea». Nadie más lo toca.

**D2 · ¿Foto abre otra pantalla o enseña ya sus fichas?** → La entrada tiene tres opciones y la de Foto lleva dentro Cámara, Fotos y Archivo.
Por qué: la foto cuesta los mismos toques que hoy. Descartado: una pantalla intermedia, un toque más en el camino más usado.

**D3 · ¿Cuándo se pregunta «¿Entre quiénes?»?** → Antes de la lista en los tres caminos, como en la web.
Por qué: los nombres viajan en la única lectura del dictado, y cada línea necesita a quién asignarla. Descartado: abrir la lista vacía sin personas.

**D4 · ¿Cuántas llamadas de IA gasta dictar?** → Las dos que ya existen, `receipt.transcribe` y `receipt.voice` (`ReceiptSplitService.readNote`). La segunda no gasta otro recibo. Escribir no usa IA ni pide su permiso.

**D5 · ¿Dónde se corrige una línea?** → En la hoja de la línea, con nombre e importe arriba; «Guardar y agregar otra» para escribir seguido.
Por qué: es una sola forma de editar en los tres caminos. Descartado: campos sueltos en cada fila, que cambiarían la revisión de la foto.

**D6 · ¿Dónde se elige la moneda?** → En la lista, para los tres caminos. Cambia la moneda de los importes, no los convierte (igual que la web).

**D7 · «Desde un recibo» de Grupos** → No usa este flujo: tiene el suyo (`GroupReceiptSplitFlow`) y sale del alcance. «Dividir una boleta» dentro de Grupos sí es este flujo y recibe las tres opciones.

**D8 · Entrar con una foto ya puesta** → Hoy ninguna entrada le pasa una foto a este flujo; no hay nada que cambiar.

**D9 · Volver atrás con la lista escrita** → Las líneas escritas a mano se conservan al volver y elegir Escribir otra vez. Elegir otro camino empieza de cero.
