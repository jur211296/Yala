---
id: 2026-12-29-paridad-cuotas-compras-1
status: done
priority: medium
area: "web, scheduled-payments"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Cuotas.tsx
  - webapp/src/client/app/Registros.tsx
  - webapp/src/client/i18n/areas/cuotas.ts
  - webapp/src/worker/escrituraCuotas.ts
  - webapp/src/worker/escrituraPlanificacion.ts
---
# Paridad app y web: Compras en cuotas: pasar un gasto y afinar el interés (1 de 2)

**Qué gana la persona.** Un gasto ya guardado pasa a cuotas y el interés sale de la cuota del banco.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-cuotas-compras-1`: ahí está cada diferencia con su captura.

## Arreglos

### No se puede sacar el interés a partir de la cuota que cobra el banco en la web (PAGO-58, media)

- **En el iPhone:** Con intereses, eliges escribir la TEA o la cuota del banco; Yala calcula la tasa.
- **En la web:** Solo la TEA.
- **Ejemplo, y prueba de cierre:** Sabes que pagas S/ 290 al mes por S/ 3,000 en 12 cuotas, pero no la TEA: en la web no puedes registrarlo bien.
- **Arreglo:** Añadir la opción; el cálculo de la tasa ya está en el servidor.
- **Código iPhone:** `Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift:250-283`, `Yala/App/Logic/Cuotas24/InteresCuotas/InteresCuotasLogic.swift:180-200`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:737-742`

### No se puede pasar a cuotas un gasto que ya existe en la web (PAGO-59, media)

- **En el iPhone:** «Pasar a cuotas» en el detalle de un gasto con tarjeta, y un selector de cuotas en Nuevo registro.
- **En la web:** Solo se crea la compra desde Cuotas; un gasto ya apuntado no se puede convertir.
- **Ejemplo, y prueba de cierre:** Apuntaste una laptop de S/ 6,000 con la tarjeta: en la web hay que borrarla y crearla otra vez en Cuotas.
- **Arreglo:** Permitir poner cuotas a un gasto de tarjeta sin ellas y enlazarlo desde Registros.
- **Nota:** El detalle de Registros en la web sí muestra «12 cuotas · Cuota 3 de 12».
- **Código iPhone:** `Yala/App/Views/Records/TransactionDetailSheet.swift:156-157`, `Yala/App/Views/Transactions/Components/RecordFormPieces.swift:277`, `Yala/App/Views/Records/TransactionDetailSheet.swift:155`, `Yala/App/Views/Records/TransactionDetailSheet.swift:175`
- **Código Web:** `webapp/src/worker/escrituraCuotas.ts:189`, `webapp/src/client/app/FilaRegistro.tsx:166`, `webapp/src/client/app/Cuotas.tsx:607`

### El interés de cada cuota no se apunta hasta que abres el iPhone (PAGO-63, media)

- **En el iPhone:** Al guardar, editar, adelantar o quitar cuotas, los gastos de interés se ajustan al momento.
- **En la web:** La web solo guarda las cuotas; los gastos de interés quedan como estaban hasta que el iPhone se abre.
- **Ejemplo, y prueba de cierre:** Registras en la web una compra de octubre de S/ 3,000 en 12 cuotas con TEA 45.5 %: los intereses de los cortes ya pasados no están en Registros ni en el saldo de la tarjeta hasta abrir la app.
- **Arreglo:** Ajustar los intereses también en el servidor.
- **Nota:** Quien solo usa la web no los vería nunca.
- **Código iPhone:** `Yala/App/Logic/Cuotas24/CompraEnCuotasService.swift:273-281`, `Yala/App/AppBootstrapper.swift:3813`
- **Código Web:** `webapp/src/worker/escrituraCuotas.ts:135-155`, `webapp/src/worker/escrituraCuotas.ts:233-251`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-31 (YAL-916). Pruebas en `webapp/test/paridad3-cuotas-compras/`.

- **PAGO-58** Con intereses se elige TEA o cuota del banco: S/ 290 al mes por S/ 3,000 en 12 equivale a una TEA de 32.31 %.
- **PAGO-59** «Pasar a cuotas» está en la fila «Cuotas» del detalle, en el menú de la fila y en la búsqueda.
- **PAGO-63** El servidor apunta, corrige o quita los intereses al guardar, editar, adelantar y quitar, con la misma marca que el iPhone para que no se
  dupliquen. Falta lo que se aprueba con cuotas desde la Bandeja: lo sigue apuntando el iPhone.
