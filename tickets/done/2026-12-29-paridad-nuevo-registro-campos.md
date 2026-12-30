---
id: 2026-12-29-paridad-nuevo-registro-campos
status: done
priority: medium
area: "web, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Apuntar.tsx
  - webapp/src/client/app/Cuotas.tsx
  - webapp/src/client/app/Favoritos.tsx
  - webapp/src/client/app/api.ts
  - webapp/src/client/i18n/areas/apuntar.ts
  - webapp/src/worker/escrituraMovimientos.ts
---
# Paridad app y web: Nuevo registro: etiquetas, necesidad y tu parte

**Qué gana la persona.** Los campos que hoy solo están en el iPhone.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-nuevo-registro-campos`: ahí está cada diferencia con su captura.

## Arreglos

### No se pueden poner etiquetas en Nuevo registro de la web (NUEVO-03, media)

- **En el iPhone:** El botón «#» abre la lista de etiquetas, con opción de crear una nueva.
- **En la web:** No hay campo de etiquetas; solo viajan las de un favorito usado, sin verse.
- **Ejemplo, y prueba de cierre:** Para marcar un gasto con «Viaje a Cusco», en la app son dos toques; en la web no se puede desde esta hoja.
- **Arreglo:** Añadir un selector de etiquetas a la hoja, con crear etiqueta. El servidor ya las acepta (tope de 20).
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:1797-1865`, `Yala/App/Views/Transactions/TagSelectorSheet.swift:119-155`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:407-408`, `webapp/src/client/app/Apuntar.tsx:670-730`

### No se puede elegir la necesidad del gasto en la web, y un favorito la pierde (NUEVO-04, media)

- **En el iPhone:** Junto a la categoría se elige Esencial, Prioritario u Opcional para ese gasto.
- **En la web:** No hay campo. Al usar un favorito que la trae, se guarda la de su categoría.
- **Ejemplo, y prueba de cierre:** Favorito «Cena» con categoría Esencial y necesidad Opcional, S/ 80: registrado en la app suma en Opcional; en la web, en Esencial.
- **Arreglo:** Aceptar la necesidad al guardar en el servidor, mostrar el selector y copiar la del favorito.
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:1248-1288`, `Yala/App/Views/Transactions/NewTransactionView.swift:3099`, `Yala/App/ViewModels/NewTransactionViewModel.swift:1171`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:282-310`, `webapp/src/client/app/api.ts:204-213`, `webapp/src/worker/escrituraMovimientos.ts:394-405`

### Falta «Mi parte» en la web (NUEVO-06, media)

- **En el iPhone:** El menú «···» calcula tu parte de un total: iguales, porcentaje, monto exacto o proporciones.
- **En la web:** No existe la calculadora; hay que hacer la cuenta aparte.
- **Ejemplo, y prueba de cierre:** Cena de S/ 180 entre 4: la app pone S/ 45 y recuerda el reparto; en la web escribes 45 a mano.
- **Arreglo:** Añadir la calculadora de «Mi parte» a la hoja web y guardar el reparto.
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:1000-1066`, `Yala/App/Views/Transactions/NewTransactionView.swift:1744-1789`, `Yala/App/Views/Shared/SplitCalculatorSheet.swift:16`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:745-763`

### No se puede registrar un gasto y compartirlo con un grupo o persona en el mismo paso en la web (NUEVO-07, media)

- **En el iPhone:** «Compartido» convierte el registro en un gasto de grupo o con personas; también desde lo leído por voz o foto.
- **En la web:** Hay que ir a Grupos o Personas y crear allí el gasto.
- **Arreglo:** Añadir «Compartido» a la hoja web que lleve al gasto de grupo con lo ya escrito.
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:1481-1506`, `Yala/App/Views/Transactions/NewTransactionView.swift:1605-1641`, `Yala/App/Views/Voice/VoiceDraftReviewCard.swift`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:670-763`, `webapp/src/client/app/GastoGrupo.tsx`

### El editor de favoritos de la web no tiene etiquetas ni necesidad (NUEVO-34, media)

- **En el iPhone:** El favorito guarda etiquetas y necesidad, y se ven en la lista.
- **En la web:** No hay esos campos ni se ven en la lista. Los que ya traía el favorito se conservan al editarlo.
- **Arreglo:** Añadir los dos campos al editor y a la fila; el servidor ya los acepta.
- **Código iPhone:** `Yala/App/Views/Favorites/FavoriteEditorView.swift`, `Yala/App/Views/Favorites/FavoriteRowView.swift`
- **Código Web:** `webapp/src/client/app/Favoritos.tsx:566-639`, `webapp/src/client/app/Favoritos.tsx:330-352`

### Las cuotas no están en Nuevo registro de la web (NUEVO-08, baja)

- **En el iPhone:** Con una tarjeta, el mismo formulario ofrece pagar en cuotas.
- **En la web:** Se registran en la pantalla Cuotas, con su propia hoja; Nuevo registro no lo menciona.
- **Ejemplo, y prueba de cierre:** Compra de S/ 1,200 en 6 cuotas: en la app, en el mismo formulario; en la web hay que saber que va por Cuotas.
- **Arreglo:** Mostrar «En cuotas» al elegir una tarjeta en la web y abrir la hoja de Cuotas con lo escrito.
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:1511-1559`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:607-700`, `webapp/src/client/app/Apuntar.tsx:689-730`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-867)

Nuevo registro de la web tiene los campos de la app: etiquetas (elegir o crear, hasta 20), necesidad, «Mi parte», «Compartido» y «En cuotas». S/ 180
entre 4 guarda S/ 45 y de dónde salió; S/ 1,200 en 6 abre la compra en cuotas ya rellena, con S/ 200 por cuota. «Compartido» está también en cada
tarjeta que lee la IA. El editor y la fila de un favorito llevan etiquetas y necesidad, y el registro que sale de él las conserva: «Cena» cuenta en
Opcional.

Pruebas: `webapp/test/paridad3-nuevo-registro/`. Capturas: `capturas/2026-12-30-paridad3-nuevo-registro/`.
