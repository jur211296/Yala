Yala
# Conciliación: rehacer edición de fila con el diseño habitual de transacciones
---
card: 
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
toca: Yala/App/Views/Accounts/Conciliador/ConciliadorEditarFilaSheet.swift, YalaTests/ConciliadorEditarFila/, tickets/done/2026-12-28-conciliador-editar-como-transaccion.md
---

## Contexto

Escrito el 2026-12-28. Jürgen probó la build 10 de Yala 2.4 y señaló con captura que la hoja para editar una transacción de la conciliación (`ConciliadorEditarFilaSheet.swift`) «no se parece en nada a nuestras páginas habituales» (t2590u). Decidió encolar directo el rediseño para que use el mismo diseño habitual de edición de transacciones (t2590s14013-respuesta).

Hoy `ConciliadorEditarFilaSheet` usa un `Form` genérico con tres bloques sueltos (Nombre, Categoría y «Monto y fecha, como en el banco»), mientras que el resto de la app usa la jerarquía visual de `NewTransactionView` e `InboxDraftEditSheet` (monto destacado arriba, tarjetas y filas del Design System de Yala, selector de categoría con el mismo estilo, modo claro y oscuro consistentes).

## Qué se pide

1. **Rediseñar `ConciliadorEditarFilaSheet.swift`** para que se vea y se sienta como nuestra pantalla habitual de edición de transacciones y borradores de la Bandeja (revisa `NewTransactionView` e `InboxDraftEditSheet` y reutiliza sus componentes y patrones del Design System de Yala).
2. **Reglas funcionales que se conservan intactas:**
   - Permite editar **nombre** (nota del borrador) y **categoría** (subcategoría, con el mismo selector `SubcategorySelectorSheet`).
   - En filas normales, el **monto** y la **fecha** vienen del banco y siguen en **solo lectura**, mostrados de forma clara y natural dentro del diseño habitual (incluyendo el texto crudo del banco como referencia discreta).
   - En **compras en cuotas completas** (`compra != nil`, YAL-715), se mantienen editables el total y la fecha de compra, además de la nota de cuota N de M, integrados con el mismo look de la pantalla.
   - Al guardar, actualiza el borrador sin insertar del modelo y marca la fila si tiene categoría, igual que hoy.
   - Conserva los `accessibilityIdentifier` existentes (`conciliador_edit_name`, `conciliador_edit_category`, `conciliador_edit_save`, `conciliador_edit_total`, `conciliador_edit_date`) para no romper pruebas existentes.
3. **Diseño y Mobbin (regla de Jürgen del 17-dic):** antes de construir la interfaz, busca en Mobbin de 2 a 4 referencias de pantallas de edición de transacciones con campos de solo lectura y cítalas en el artifact de cierre. Verifica capturas en modo claro y modo oscuro.
4. **Textos:** español neutro latinoamericano y en los 16 idiomas si agregas algún texto nuevo, en su propio bloque. El catálogo de textos (`Yala/Resources`) no se reserva.
5. **Pruebas:**
   - Pruebas en `YalaTests/ConciliadorEditarFila/` y comprobación visual en simulador (modo claro y oscuro).
   - Permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP (tope: 2 simuladores en la Max, 1 en la Mini). Compila una vez y corre las pruebas filtradas sin recompilar.
6. **Cierre y entrega:**
   - Commits y PR sin firma de IA (el hook la rechaza).
   - Deja la nota en `tickets/done/2026-12-28-conciliador-editar-como-transaccion.md` y termina con `/cerrar-total` (cierre autónomo).

## Qué NO hay que tocar

- No cambies el motor de conciliación ni la aprobación de borradores de la Bandeja.
- No cambies el comportamiento de `NewTransactionView` ni `InboxDraftEditSheet`.

## Paso 0 — decisiones

**D1 · ¿Qué molde se sigue?** → decidido: el de Nuevo registro y el editor de la Bandeja: nombre centrado, monto grande con su cápsula de moneda, chip de categoría, fecha abajo y «Guardar» ancho. Por qué: es lo que Jürgen llama «nuestras páginas habituales». Alternativa descartada: retocar el `Form` con otros colores.

**D2 · ¿Cómo se ve que el monto y la fecha no se tocan?** → decidido: el monto es texto en su sitio de siempre y con su color, la moneda no lleva flecha, la fecha lleva un candado en vez del calendario, y una línea discreta dice «Monto y fecha, como en el banco» con el texto crudo debajo. Por qué: se leen como dato, no como control apagado. Alternativa descartada: campos deshabilitados en gris, que parecen un error.

**D3 · ¿Y en una compra en cuotas completa?** → decidido: el mismo diseño, con el total escribible y la fecha como chip que abre el calendario habitual, topada al fin del período como hoy. La referencia dice «Cuota N de M», lo que cobró el banco y su texto. Alternativa descartada: otra hoja.

**D4 · ¿Se reutiliza `InboxDraftEditSheet`?** → decidido: no, solo sus piezas compartidas. Por qué: esa hoja aprueba y guarda, y el borrador de aquí no está insertado. Alternativa descartada: añadirle un modo, que cambiaría su comportamiento.

**D5 · ¿Textos nuevos?** → decidido: ninguno; se usan los que ya están en los 16 idiomas.

**D6 · La necesidad («Opcional ▾») bajo la categoría** → decidido: no sale. Por qué: hoy esta hoja no la edita y el encargo solo abre nombre y categoría. Alternativa descartada: enseñarla sin que haga nada.
