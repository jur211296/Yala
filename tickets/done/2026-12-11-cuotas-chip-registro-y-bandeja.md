---
id: 2026-12-11-cuotas-chip-registro-y-bandeja
status: done
priority: medium
area: "cuotas, registros, bandeja"
created: 2026-12-11
updated: 2026-12-11
source: "encargo 2026-12-11-cuotas-chip-registro-y-bandeja · decisiones 3B y 2A de Jürgen sobre las maquetas (https://claude.ai/artifact/1ouYeim6YrBjXRog2MPbFH) · card YAL-386"
---

# Cuotas desde el registro: chip junto a «Yo» en Nuevo registro y en la Bandeja

Card: [YAL-386](https://linear.app/yala-pe/issue/YAL-386/cuotas-desde-el-registro-chip-junto-a-yo-en-nuevo-registro-y-bandeja).
Construye los puntos 3 (opción B) y 2 (opción A) de `tickets/backlog/2026-12-11-cuotas-desde-el-registro.md`. Los
puntos 1 y 4 los hizo YAL-385 (`tickets/done/2026-12-11-cuotas-fila-detalle-y-primera-cuota.md`). Decisiones tomadas
sin consultar: `## Paso 0` de `encargos/lanzados/2026-12-11-cuotas-chip-registro-y-bandeja.md`.

## Qué cambia para quien usa la app

**3B · Nuevo registro.** Con un gasto y una tarjeta de crédito elegida, a la derecha de «Yo» sale el chip **«1 cuota»**
(si no hay grupos ni personas, el chip va solo en esa fila). No sale con débito, efectivo, ingreso, transferencia, con
un grupo o persona en «Yo», ni con «Mi parte». Tocarlo abre el formulario de cuotas entero encima de Nuevo registro;
«Listo» vuelve con el chip en **«6 cuotas»** (relleno índigo) y «Guardar» guarda el gasto ya con esas cuotas. Cancelar
deja el chip como estaba; «Quitar las cuotas», dentro del formulario, lo vuelve a 1. Cambiar a una cuenta que no es de
crédito quita el chip, lo vuelve a 1 y avisa: «Las cuotas solo van con tarjeta de crédito». Al editar un gasto guardado
el chip enseña sus cuotas y tocarlo abre «Editar cuotas»; los cambios se guardan con el registro.

**2A · Editor de la Bandeja.** El mismo chip, con las mismas reglas, al lado de «Yo». Abre el mismo formulario antes de
aprobar, y el borrador se aprueba ya con esas cuotas. Deslizar para aprobar y aprobar en lote no preguntan.

**Accesibilidad.** Etiqueta «Cuotas», valor «6 cuotas», pista «Elige en cuántas cuotas lo pagas», toque de 44 pt. Con
texto de accesibilidad «Yo» y el chip van uno debajo del otro (`ViewThatFits`). Textos en los 16 idiomas.

## Qué se tocó

- `CompraEnCuotasService`: `CuotasChipLogic` (cuándo se ve el chip, qué pasa al cambiar de cuenta, qué hace al
  guardar), `CuotasElegidas`, `elegidas(de:)`, `escribir` (sin guardar, para la Bandeja), `aplicar`, y `primeraCuota` /
  `primerPago`: el formulario y lo que se guarda salen del mismo cálculo de 4A.
- `CompraEnCuotasEditorView`: modo `.previa` (antes de guardar el gasto): «Listo» devuelve lo elegido y no guarda nada.
- `RecordFormPieces`: `CuotasChip`, `CompartidoYCuotasRow`, `CuotasChipPresentacion`, `CuotasChipText`.
- `NewTransactionView` e `InboxDraftEditSheet`: la fila, el formulario y el guardado con cuotas.
- 16 × `Cuotas24.strings`: cinco claves nuevas.

## Cómo se probó

- Unitarias `YalaTests/Cuotas24/ChipRegistro/CuotasChipRegistroTests` (18 casos). Mutantes en rojo: quitar «es tarjeta»
  de la regla del chip, y no quitar las cuotas al pasar un gasto guardado a débito.
- XCUITest `CuotasChipRegistroUITests`: el chip sale con la Visa y no con ahorros; 6 cuotas y guardar deja el gasto en
  cuotas en su detalle; la Bandeja aprueba con 6 cuotas; con ahorros el chip se va.
- Capturas (`CuotasChipRegistroCapturasUITests`) en el iPhone SE y el Pro Max, claro y oscuro, normal y AX5. Sacadas
  antes de integrar 4A: el pie del formulario es el de antes.

## Encontrado

- Con texto AX5, Nuevo registro abre desplazado hacia el monto: el chip y la descripción quedan arriba y se ven al
  subir. No lo cambia este trabajo (la descripción ya quedaba ahí).
- En el Pro Max a AX5, el chip de cuenta de la barra de abajo corta «Visa QA» en «Vi s…». Previo a este cambio.
