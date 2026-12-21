Yala
# Boleta: imagen compartida detallada, bien escrita y sin los dos fallos

---
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: high
card: YAL-656
release: no
depende: Yala/boleta-hoja-linea-selector-y-reparto
toca: Yala/App/Views/DividirBoleta/DividirBoletaShareCard.swift, Yala/App/Views/DividirBoleta/DividirBoletaResultStep.swift, Yala/App/Views/DividirBoleta/DividirBoletaModel.swift, Yala/App/Views/DividirBoleta/DividirBoletaTexto.swift, Yala/App/Logic/DividirBoleta/DividirBoletaLogic.swift, Yala/Resources/*.lproj/DividirBoleta.strings, YalaTests/DividirBoletaImagenDetallada/, tickets/done/boleta-imagen-compartida-detallada.md
---

Escrito: 2026-12-21, hora de Lima. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en `origin/2.4`.

## Contexto

Jürgen usó por primera vez «Dividir una boleta» en una cena real de 13 personas (20-dic-2026) y sintió que la imagen compartida se expresaba mal. Se preparó una propuesta con maquetas (artifact público https://claude.ai/artifact/96A1odsE3dtmTvsPCzpq1B; fuente en `docs/propuestas/2026-12-20-redisenio-division-boleta/index.html`, nota en `tickets/done/maquetas-redisenio-division-boleta.md`: léelos). El 21-dic-2026 Jürgen eligió **selector de personas = B**, **reparto flexible = B** e **imagen compartida = A**, y explicó: «no podemos no ofrecer la opción bien detallada porque hay personas que necesitan corroborar al céntimo».

Esta pieza depende de la anterior («Boleta: hoja de la línea con selector de personas y reparto flexible»), que agrega el reparto por porciones, % o monto en cada línea. Por eso espera en la cola a que esa termine. Antes de tocar código, confirma en `origin/2.4` que ese reparto ya está; si no está, parte de lo que haya y deja anotado qué faltó.

**Imagen A, «Mismo molde, bien escrito»:** se arregla lo que se lee mal sin cambiar la forma. Una tarjeta por persona, con un renglón por ítem y su fracción («Opción ilimitada de pollo · 1/12 de S/ 1,188.00» y a la derecha lo que le toca), la tarjeta de quien pagó primero con lo que consumió y la marca «pagó · su parte», el título «Detalle de la boleta», el nombre de la salida arriba, la regla de la propina dicha («Propina · por igual entre 13») y los dos fallos corregidos. Es más larga que hoy a propósito: lo importante es que cada persona pueda comprobar su parte al céntimo.

Lo que hoy se lee mal (de la propuesta): «12 Opción ilimitada de pollo (entre 12) S/ 99.00» parece «pedí 12 pollos» y no muestra el total de la línea; lo de cada uno es un párrafo con puntos donde los montos se parten de renglón; la parte de quien pagó queda al fondo como línea suelta; el detalle no tiene título; arriba dice «BOLETA» cuando la IA no lee el local y no hay dónde escribirlo; la propina no dice cómo se partió.

Los dos fallos, con causa medida:
- Monto encogido (Raqs, Gaby): `AmountLabel` en `DividirBoletaShareCard.swift` (líneas 103-105) permite encoger al 60 % (`minimumScaleFactor(0.6)`) y fija el ancho pero no el alto. `.fixedSize()` en los dos ejes lo corrige; confírmalo en simulador con la cena de 13.
- Rayita fucsia suelta: en el diseño «Yala», el pie (línea 296) dibuja un rectángulo rosa pegado a la izquierda, pero el logo ya trae su propia rayita y tiene margen transparente. Se quita ese rectángulo; los diseños «Boleta» y «Clara» no fallan.

Diseño: la guía visual exacta es la maqueta A del frente 3 del artifact. Referencias de Mobbin citadas en la propuesta (regla de diseño: consúltalas): GoPay «Detalle de la boleta escaneada» https://mobbin.com/screens/465e2773-660b-4a11-b7af-fb9747fef87e (cantidad separada del nombre, «Chinese Buffet ×4», y total por línea) y Splitwise «Review & submit» https://mobbin.com/screens/8650b37f-9bba-4977-81ec-6a6239c921ee (persona, sus ítems y su monto). Sigue `BRAND-VOICE.md` y el sistema visual de Yala; textos en español neutro latinoamericano. La imagen habla de quien la manda en tercera persona y con su nombre.

## Qué se pide

1. **Imagen A en los tres diseños** (Clara, Yala y Boleta): tarjeta por persona con un renglón por ítem, su fracción o parte y su monto; quien pagó primero con «pagó · su parte»; título «Detalle de la boleta»; nombre de la salida arriba.
2. **Cantidad separada del nombre:** «Opción ilimitada de pollo × 12» en el detalle, separando la cantidad que la IA deja dentro del nombre solo al mostrar, sin cambiar el dato guardado.
3. **Propina con su regla:** «por igual entre 13» o «en proporción a lo consumido», según cómo se repartió.
4. **Líneas no parejas:** si una línea se partió por porciones, % o monto, la imagen dice cómo («Chicha milagrosa · Raqs 60 %», porciones o monto), para que se pueda corroborar al céntimo.
5. **Los dos fallos corregidos:** monto a tamaño fijo y sin la rayita suelta del diseño «Yala».
6. **Título de la salida editable** en el resultado: si la IA no lee el local, la persona lo escribe («Cena del domingo»); nunca sale solo «BOLETA». El texto llega a la imagen.
7. **Textos** nuevos en `DividirBoletaTexto.swift` y en `DividirBoleta.strings` de los 16 idiomas.
8. **Tests** nuevos en `YalaTests/DividirBoletaImagenDetallada/`: textos de fracción y total por línea, propina con su regla, línea en % y en porciones, título con y sin nombre leído, y montos al mismo tamaño. Deja capturas de la imagen con la cena de 13 en los tres diseños.
9. Nota de cierre en `tickets/done/boleta-imagen-compartida-detallada.md`.

## Qué NO hay que tocar

- La hoja de la línea, el selector y el cálculo del reparto flexible, salvo leer el dato que dejó la pieza anterior.
- «Dividir con IA» de Grupos y su imagen.
- La web (`webapp/`), el backend y el Gateway. No despliegues nada.
- Solo se escriben los archivos de `toca:` (y los índices generados que el cierre exige).

## Reglas de trabajo

- Commits y PR **sin firma de IA** (nada de «Generated with…» ni coautorías de herramientas).
- Arranca sobre la rama base `2.4`. Gate después del CI del PR anterior: justo antes del gate, mira si el PR anterior (el de la pieza de la hoja de la línea) sigue en CI; si sigue, espera a que entre y rebasa una sola vez, con el simulador apagado; si `2.4` no se movió, sigue de frente; si ese CI falla, no esperes: rebasa con lo que haya y sigue. El build y el simulador van después de ese rebase, una sola vez. Deja el PR en **auto-merge apenas queda abierto, con el CI en marcha**; prohibido esperar el CI o el merge.
- Pipeline serial de Yala: limpiar, build con `xcodebuild -jobs 2` sin simulador booteado, arrancar 1 simulador, pruebas, apagar. Compila una vez con `xcodebuild build-for-testing` y corre las pruebas filtradas con `test-without-building`; la suite completa, una sola vez antes del PR.
- Tienes permiso explícito para usar un **segundo simulador** o el **iPhone 14 de QA** por DeviceMCP si hace falta validar (tope: 2 simuladores en la Max, 1 en la Mini).
- Al cerrar: apaga y limpia los simuladores que usaste, borra el DerivedData de tu worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Guarda la imagen compartida de antes y de después (cena de 13, los tres diseños) en `~/Claude/entregas/<nombre-de-la-sesión>/evidencia/`.
- **Prohibido desplegar** a producción desde la sesión.
- Cierra con `/cerrar-total`.

## Cómo se sabe que está bien

- Un amigo que recibe la imagen ve, por persona, cada ítem en su renglón con su fracción o parte y su monto, y puede corroborar al céntimo; quien pagó va primero con lo que consumió.
- La cantidad ya no se confunde con el nombre, el detalle tiene título, arriba va el nombre de la salida y la propina dice cómo se partió.
- Una línea partida por porciones, % o monto se entiende en la imagen.
- Con 13 personas, todos los montos salen del mismo tamaño y ningún diseño tiene la rayita suelta.
- Tests nuevos y suites de la imagen de Dividir boleta en verde. PR a 2.4 con la nota en `tickets/done/`.

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

1. **Base.** La pieza previa (PR 1637, hoja de la línea con reparto flexible) estaba abierta en auto-merge, no en `origin/2.4`. Se parte de su rama (su dato `ReceiptSplitLine.split` ya existe) y se rebasa sobre `2.4` cuando entre.
2. **Alcance de la imagen A.** Se aplica a «Con detalle» en los tres diseños. «Solo resumen» sigue con una fila por deudor y gana el título de la salida y los montos fijos.
3. **Forma del contenido.** «Con detalle» pasa a tarjetas por persona (quien pagó primero, marca «pagó · su parte») + «Detalle de la boleta». Desaparecen la línea suelta «La parte de…», los ítems en párrafo y «Entre todos» por línea. Dos pruebas viejas fuera del `toca:` se actualizan al camino nuevo (aprobado por el bot: opción A, sin aflojar comprobaciones).
4. **Fracciones.** Partes iguales: «1/12 de S/ 1,188.00»; línea de una sola persona: «entero» (maqueta A); porciones: «2/5 de …»; %: «60 % de …»; monto: «monto fijo de …».
5. **Detalle por línea.** Iguales: «Entre 12 · S/ 99.00 c/u» (el «c/u» solo si la división es exacta: con un céntimo que rota sería falso); porciones «Raqs ×2 · Caro ×1»; % «Raqs 60 % · …»; monto «Raqs S/ 120.00 · …»; una persona: su nombre.
6. **Propina y extras.** «por igual entre 13» o «en proporción a lo consumido»; «solo para» se dice como «por igual entre N» y los nombres.
7. **Cantidad.** Se separa solo al mostrar: delante («12 Opción…», «2x Ceviche») o detrás con marca («Gaseosa ×2»). Una cantidad de 1 no se enseña; un número que es medida («1 L», «500 ml») se queda en el nombre.
8. **Título de la salida.** Campo nuevo en el resultado («Nombre de la salida»), nace con el local que leyó la IA, tope 48 letras. Vacío: la imagen no lleva título (nunca «BOLETA»). En la cabecera del reparto, si está vacío, sigue «Boleta».
9. **Evidencia del antes.** La captura real de la cena (diseño «Yala») guardada en la propuesta; las de «Clara» y «Boleta» del antes no se recompilan (exigiría un build extra antes del rebase que el encargo pide hacer una sola vez).
