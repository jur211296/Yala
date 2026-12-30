---
id: 2026-12-29-paridad-dividir-boleta-2
status: done
priority: medium
area: "web, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Apuntar.tsx
  - webapp/src/client/app/DividirBoleta.tsx
  - webapp/src/client/app/apuntar/CapturaIA.tsx
  - webapp/src/worker/groupsWrite.ts
---
# Paridad app y web: Dividir boleta: propina, porciones e imagen (2 de 2)

**Qué gana la persona.** La propina se recalcula, un plato se parte y el reparto se comparte como imagen.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-dividir-boleta-2`: ahí está cada diferencia con su captura.

## Arreglos

### En la web tu parte de la boleta solo va a la Bandeja (NUEVO-52, media)

- **En el iPhone:** Puedes registrarla al momento, o mandarla a la Bandeja.
- **En la web:** «Registrar mi parte» la deja en la Bandeja, sin cuenta ni categoría; hay que ir allí a completarla.
- **Ejemplo, y prueba de cierre:** Tu parte es S/ 38.40: en la app queda registrada en ese paso; en la web no baja tu saldo hasta aprobarla.
- **Arreglo:** Abrir Nuevo registro con el monto y la descripción puestos; dejar la Bandeja como segunda opción.
- **Código iPhone:** `Yala/App/Logic/DividirBoleta/DividirBoletaLogic.swift:268-291`, `Yala/App/Views/DividirBoleta/DividirBoletaResultStep.swift`
- **Código Web:** `webapp/src/client/app/DividirBoleta.tsx:330-349`, `webapp/src/client/app/DividirBoleta.tsx:712-716`

### La web no reconoce apodos al decir quién comió qué (NUEVO-56, baja)

- **En el iPhone:** Entiende apodos, diminutivos y nombres mal escritos.
- **En la web:** Solo el nombre completo o su primera palabra.
- **Ejemplo, y prueba de cierre:** En la mesa está «Carolina» y dices «Caro comió la ensalada»: la app se la asigna; la web avisa que no la encontró y la reparte entre todos.
- **Arreglo:** Llevar a la web el reconocimiento de nombres de la app.
- **Código iPhone:** `Yala/App/Logic/ReceiptSplitLogic.swift:484-701`
- **Código Web:** `webapp/src/worker/groupsWrite.ts:727-752`

### Se llega y se empieza de formas distintas (NUEVO-57, baja)

- **En el iPhone:** También se entra desde Imagen. Acepta archivos y PDF, y la frase de quién comió qué se puede dictar.
- **En la web:** Se entra solo desde Personas o Grupos y con una foto; la frase se escribe.
- **Arreglo:** Añadir la entrada en la captura con foto de la web.
- **Código iPhone:** `Yala/App/Views/Image/ImageSelectionView.swift:430-433`, `Yala/App/Views/Groups/GroupsContainerView.swift:153`, `Yala/App/Views/Groups/GroupsContainerView.swift:1098`
- **Código Web:** `webapp/src/client/app/DividirBoleta.tsx:442-456`, `webapp/src/client/app/Personas.tsx:346-353`, `webapp/src/client/app/Grupos.tsx:904`

### Los topes de personas y nombres son distintos (NUEVO-59, baja)

- **En el iPhone:** Hasta 20 personas y nombres de 24 letras.
- **En la web:** Sin tope de personas y nombres de 40 letras.
- **Arreglo:** Igualar los topes.
- **Código iPhone:** `Yala/App/Logic/DividirBoleta/DividirBoletaLogic.swift:44-46`
- **Código Web:** `webapp/src/client/app/DividirBoleta.tsx:137-144`, `webapp/src/client/app/DividirBoleta.tsx:518`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-854)

Los cuatro arreglos están en la web. «Registrar mi parte» abre Nuevo registro con el monto y el comercio puestos, y la
Bandeja queda como segunda opción. Se reconocen apodos, diminutivos y erratas con las reglas de la app, se entra a Dividir
una boleta desde la captura con foto, y caben 20 personas con nombres de 24 letras.

Pruebas: `webapp/test/paridad2-captura-boleta/boleta.test.ts`.
