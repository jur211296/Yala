---
id: 2026-12-29-paridad-dividir-boleta-1
status: done
priority: high
area: "web, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/DividirBoleta.tsx
  - webapp/src/client/app/dividir-boleta.css
  - webapp/src/worker/groupsWrite.ts
---
# Paridad app y web: Dividir boleta: propina, porciones e imagen (1 de 2)

**Qué gana la persona.** La propina se recalcula, un plato se parte y el reparto se comparte como imagen.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-dividir-boleta-1`: ahí está cada diferencia con su captura.

## Arreglos

### La propina nueva no se comporta igual (NUEVO-53, alta)

- **En el iPhone:** Se añade con 10 % editable, ya incluida en proporción, y se recalcula si cambias la boleta.
- **En la web:** Se añade con 10 % fijo, «Sin incluir», y no se recalcula al cambiar las líneas.
- **Ejemplo, y prueba de cierre:** Consumo de 100 más propina: app, total 110; web, total 100 hasta que la incluyas. Incluida, si quitas un plato de 40, la app baja la propina a 6 (total 66) y la web la deja en 10 (total 70).
- **Arreglo:** Guardar el porcentaje en la línea, recalcularlo al cambiar el consumo, dejarlo editable e incluirla de entrada.
- **Código iPhone:** `Yala/App/Logic/DividirBoleta/DividirBoletaLogic.swift:568-608`, `Yala/App/Logic/ReceiptSplitLogic.swift:246-252`
- **Código Web:** `webapp/src/client/app/DividirBoleta.tsx:262-274`, `webapp/src/client/app/DividirBoleta.tsx:250-251`, `webapp/src/client/app/DividirBoleta.tsx:612-619`, `webapp/src/worker/groupsWrite.ts:495-497`

### En el celular se enciman los tres botones de «Dividir una boleta» (NUEVO-90, media)

- **En el iPhone:** Las opciones se leen completas.
- **En la web:** «Foto de la boleta», «Dictar el recibo» y «Escribir a mano» se enciman entre sí y se salen de su recuadro.
- **Ejemplo, y prueba de cierre:** Web en un celular de 390 px: Grupos › un grupo › Dividir una boleta.
- **Arreglo:** En la web: pasar a dos líneas o a icono arriba y texto abajo cuando no entran.
- **Nota:** Visto el 29-dic en la web local, en español.
- **Código iPhone:** `Yala/App/Views/DividirBoleta/DividirBoletaSteps.swift`
- **Código Web:** `webapp/src/client/app/DividirBoleta.tsx:416`

### La web no reparte un plato por porciones, porcentaje o monto (NUEVO-54, media)

- **En el iPhone:** Cada línea se puede repartir por igual o personalizar: porciones, porcentaje o monto.
- **En la web:** Solo se marca quién lo comió, y se divide en partes iguales.
- **Ejemplo, y prueba de cierre:** Una pizza de S/ 60 en la que uno comió 3 porciones y otro 1: la app da 45 y 15; la web, 30 y 30.
- **Arreglo:** Añadir reparto personalizado por línea.
- **Código iPhone:** `Yala/App/Logic/DividirBoleta/DividirBoletaLogic.swift:358`, `Yala/App/Logic/ReceiptSplitLogic.swift:64`, `Yala/App/Logic/ReceiptSplitLogic.swift:366`, `Yala/App/Views/DividirBoleta/DividirBoletaReviewStep.swift:184`
- **Código Web:** `webapp/src/client/app/DividirBoleta.tsx:387-398`, `webapp/src/client/app/DividirBoleta.tsx:552-573`, `webapp/src/worker/groupsWrite.ts:491-498`, `webapp/src/client/app/DividirBoleta.tsx:599`, `webapp/src/worker/groupsWrite.ts:483`

### La web no crea la imagen del reparto para compartir, ni el detalle por persona (NUEVO-55, media)

- **En el iPhone:** El resultado se comparte como imagen y puedes ver qué pagó cada uno.
- **En la web:** Solo una lista con el total de cada persona.
- **Arreglo:** Crear la imagen como ya se hace en el resumen de un grupo y desplegar el detalle por persona.
- **Código iPhone:** `Yala/App/Views/DividirBoleta/DividirBoletaResultStep.swift`, `Yala/App/Views/DividirBoleta/DividirBoletaResultStep.swift:356`
- **Código Web:** `webapp/src/client/app/DividirBoleta.tsx:641-659`, `webapp/src/client/app/DividirBoleta.tsx:1`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-854)

Los cuatro arreglos están en la web. La propina se guarda como % y se recalcula sola, cada línea se parte en iguales,
porciones, % o monto, el detalle de cada quien se despliega y el reparto se comparte como imagen o texto. A 390 px los tres
botones de origen llevan el icono arriba.

- Desde Personas la propina entra en proporción. En un grupo se sigue eligiendo cómo entra (Jürgen, 5-nov-2026).
- La imagen tiene un solo diseño; el iPhone, tres.

Pruebas: `webapp/test/paridad2-captura-boleta/boleta.test.ts`.
