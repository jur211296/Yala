---
id: 2026-12-29-paridad-cuotas-compras-2
status: done
priority: medium
area: "web, scheduled-payments"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Cuotas.tsx
  - webapp/src/client/i18n/areas/cuotas.ts
  - webapp/src/worker/escrituraCuotas.ts
---
# Paridad app y web: Compras en cuotas: pasar un gasto y afinar el interés (2 de 2)

**Qué gana la persona.** Un gasto ya guardado pasa a cuotas y el interés sale de la cuota del banco.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-cuotas-compras-2`: ahí está cada diferencia con su captura.

## Arreglos

### No se puede pasar a cuotas parte del saldo inicial de una tarjeta en la web (PAGO-65, media)

- **En el iPhone:** Eliges cuánto, cuántas cuotas quedan y la próxima; también se edita o se devuelve al saldo.
- **En la web:** Se ve en la lista con «cámbiala desde tu iPhone».
- **Arreglo:** Formulario equivalente en la web.
- **Código iPhone:** `Yala/App/Views/Planning/Cuotas24/SaldoInicialEnCuotas/SaldoInicialEnCuotasView.swift:1`, `Yala/App/Views/Records/TransactionDetailSheet.swift:160`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:368`, `webapp/src/client/i18n/areas/cuotas.ts:1062`

### La web no pregunta si la compra ya iba en cuotas en el banco (PAGO-60, baja)

- **En el iPhone:** Si el corte de la compra ya cerró, ofrece «Ya iba en cuotas en el banco» o «La paso ahora».
- **En la web:** Conserva lo guardado, sin poder cambiarlo.
- **Ejemplo, y prueba de cierre:** Compra del 5-dic con corte el 10, editada el 29-dic: en la app puedes pasar la primera cuota del 5-ene al 5-feb con esa opción; en la web, solo sumando meses de gracia.
- **Arreglo:** Añadir la pregunta con las dos fechas.
- **Código iPhone:** `Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift:190-236`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:624-648`, `webapp/src/worker/escrituraCuotas.ts:200-210`

### La web no explica de dónde sale la primera cuota ni ofrece poner las fechas de la tarjeta (PAGO-61, baja)

- **En el iPhone:** «Entra en tu corte del 10 ene · la pagas el 5 feb» y «Poner las fechas de la tarjeta» si faltan.
- **En la web:** Solo la fecha.
- **Arreglo:** Añadir la frase y el enlace a la cuenta.
- **Código iPhone:** `Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift:350-360`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:743-751`

### La web no avisa de que la última cuota es distinta ni de que el interés se apunta aparte (PAGO-62, baja)

- **En el iPhone:** «La última cuota es de S/ 33.34 para cuadrar los céntimos» y la nota del interés.
- **En la web:** Solo cuota, interés total y total.
- **Ejemplo, y prueba de cierre:** S/ 100 en 3 sin intereses: 33.33, 33.33 y 33.34 en los dos; solo la app lo dice al crear.
- **Arreglo:** Añadir ambas frases.
- **Código iPhone:** `Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift:376-385`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:758-767`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-31 (YAL-916). Pruebas en `webapp/test/paridad3-cuotas-compras/`.

- **PAGO-60** Si el corte de la compra ya cerró, la web pregunta «Ya iba en cuotas en el banco» o «La paso ahora», con sus dos fechas (5-ene o 5-feb en el ejemplo).
- **PAGO-61** La hoja dice de dónde sale la primera cuota y, sin fechas en la tarjeta, enlaza «Poner las fechas de la tarjeta».
- **PAGO-62** Avisa de la última cuota distinta (S/ 33.34 en S/ 100 en 3) y de que el interés se apunta aparte.
- **PAGO-65** Una parte del saldo inicial de una tarjeta pasa a cuotas, se cambia y se devuelve. Necesita aplicar `web9_34_paridad_saldo_inicial_cuotas.sql`;
  sin él, solo esa función contesta que aún no está activada.
