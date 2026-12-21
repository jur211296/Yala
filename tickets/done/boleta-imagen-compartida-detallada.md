---
id: boleta-imagen-compartida-detallada
status: done
area: groups
created: 2026-12-21
updated: 2026-12-21
source: Jürgen tras la cena de 13 con «Dividir una boleta» (20-dic-2026); eligió la imagen A el 21-dic («hay personas que necesitan corroborar al céntimo»); card YAL-656
---

# Boleta: imagen compartida detallada, bien escrita y sin los dos fallos

Piezas 1, 2, 7, 8 y 10 del plan de `tickets/done/maquetas-redisenio-division-boleta.md`, con la imagen A («Mismo molde,
bien escrito»). Va sobre la hoja de la línea (`tickets/done/boleta-hoja-linea-selector-y-reparto.md`): lee el reparto
flexible que esa pieza deja en cada línea.

## Qué cambia para quien usa la app

- **«Con detalle»** pasa a una tarjeta por persona. Quien pagó va primero, con la marca «pagó · su parte» y lo que
  consumió. Cada ítem va en su renglón con su fracción y su monto: «Opción ilimitada de pollo · 1/12 de S/ 1,188.00 ·
  S/ 99.00». Una línea de una sola persona dice «entero».
- Debajo, **«Detalle de la boleta»**: cada línea una vez, con la cantidad aparte del nombre («Opción ilimitada de pollo
  × 12»), cómo se partió («Entre 12 · S/ 99.00 c/u») y su total.
- **La propina dice su regla**: «por igual entre 13» o «en proporción a lo consumido». El «c/u» solo sale si la división
  es exacta: con un céntimo que rota sería falso.
- **Las líneas no parejas se entienden**: en %, «60 % de S/ 220.00» en la tarjeta y «Caro 30 % · Raqs 60 % · Gaby 10 %»
  en el detalle; por porciones, «2/5 de …» y «Raqs ×2»; por monto, «monto fijo de …» y el monto de cada uno.
- **Nombre de la salida**: campo nuevo en el resultado, arriba de «Qué incluye». Nace con el local que leyó la IA; si no
  leyó ninguno, la persona escribe «Cena del domingo». Llega arriba de la imagen. Vacío, la imagen no lleva título:
  nunca más «BOLETA» a secas.
- **Los dos fallos**: ningún monto de la imagen se encoge (con 13 personas, los de Raqs y Gaby salían más chicos) y el
  diseño «Yala» ya no dibuja la rayita rosa suelta junto al logo.
- «Solo resumen» sigue igual (una fila por quien debe), con el título de la salida y los montos fijos.

## Qué se tocó

- `DividirBoletaLogic.swift`: el contenido de la imagen (`PersonCard`, `ItemRow`, `DetailLine`, `title`) y su armado;
  `splitQuantity` separa la cantidad solo al mostrar (el dato guardado no cambia). Dos colores nuevos de la paleta.
- `DividirBoletaShareCard.swift`: «Con detalle» en los tres diseños, `AmountLabel` con `.fixedSize()` en los dos ejes y
  todos los montos por él, sin `minimumScaleFactor`; sin el rectángulo rosa del pie de «Yala».
- `DividirBoletaModel.swift` (`outingTitle`) y `DividirBoletaResultStep.swift` (campo «Nombre de la salida», repintado
  con una pausa de 250 ms al escribir).
- Textos nuevos en los 16 `DividirBoleta.strings`; se retiran `image.payerPart`, `image.everyone` e `image.sharedBy`.
- Dos pruebas viejas fuera del `toca:` pasaron al camino nuevo sin aflojar nada (aprobado por el bot, opción A):
  `DividirBoletaImagenTests` y `EntreTodosEsTodaLaMesaTests`.

## Pruebas

`YalaTests/DividirBoletaImagenDetallada/DividirBoletaImagenDetalladaTests`: quien pagó primero, fracción y total por
línea, renglones que suman cada tarjeta y tarjetas que suman el total al céntimo (propina por igual y en proporción),
cantidad aparte, propina con su regla, líneas en %, porciones y monto, título con y sin local leído, montos fijos y sin
la rayita (lectura de la fuente), contraste AA de los colores nuevos y la cena de 13 pintada en los tres diseños.

## Fuera

- La pieza 9 (imagen B, una fila por persona) no entra: Jürgen eligió A.
- «Dividir con IA» de Grupos y su imagen no se tocaron.
