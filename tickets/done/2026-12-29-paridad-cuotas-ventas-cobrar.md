---
id: 2026-12-29-paridad-cuotas-ventas-cobrar
status: done
priority: high
area: "web, scheduled-payments"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Cuotas.tsx
  - webapp/src/client/app/Pagos.tsx
  - webapp/src/client/app/Personas.tsx
  - webapp/src/client/i18n/areas/cuotas.ts
  - webapp/src/worker/escrituraCuotas.ts
  - webapp/src/worker/groups.ts
  - webapp/src/worker/lecturas/cuotas.ts
  - webapp/src/worker/lecturas/pagos.ts
  - webapp/src/worker/lecturas/personas.ts
  - webapp/src/worker/rutasEscritura.ts
---
# Paridad app y web: Ventas en cuotas: quién te debe y cuánto

**Qué gana la persona.** La venta dice quién te compró, suma en su saldo y se cobra desde la web.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-cuotas-ventas-cobrar`: ahí está cada diferencia con su captura.

## Arreglos

### Lo que alguien te debe por una venta en cuotas no suma en la web (PAGO-10, alta)

- **En el iPhone:** La ficha de la persona suma lo que falta cobrar de sus ventas y las lista.
- **En la web:** El saldo de la persona no las cuenta y no aparecen.
- **Ejemplo, y prueba de cierre:** Diego te debe S/ 100 de una cena y S/ 1,500 de una venta. App: te debe S/ 1,600. Web: te debe S/ 100.
- **Arreglo:** Sumar en el servidor lo que falta de las ventas de esa persona y añadir su bloque a la ficha.
- **Nota:** Puede coincidir con una fila del área de Personas.
- **Código iPhone:** `Yala/App/Views/Compartido/CompartidoPersonDetailView.swift:229`, `Yala/App/Views/Planning/VentasEnCuotas24/VentasFichaBloque.swift:24-75`, `Yala/App/Views/Compartido/CompartidoPersonDetailView.swift:216`, `Yala/App/Views/Compartido/CompartidoPersonDetailView.swift:226`, `Yala/App/Logic/VentasEnCuotas24/VentasEnFicha.swift:16`
- **Código Web:** `webapp/src/worker/groups.ts:265-277`, `webapp/src/client/app/Personas.tsx:152-180`, `webapp/src/worker/lecturas/personas.ts:87`, `webapp/src/client/app/Personas.tsx:89`

### No se puede cobrar una cuota de una venta en la web (PAGO-11, alta)

- **En el iPhone:** «Cobré» y «Una parte», con fecha y monto; el dinero entra en la cuenta.
- **En la web:** Solo lectura.
- **Ejemplo, y prueba de cierre:** Diego te paga S/ 150 de una cuota de S/ 300: en la app queda «150.00 de 300.00»; en la web no se puede apuntar en la venta.
- **Arreglo:** Escritura en la web que cree el registro enlazado a la venta y ajuste la próxima cuota.
- **Código iPhone:** `Yala/App/Views/Planning/VentasEnCuotas24/VentaCuotasDetailView.swift:197-222`, `Yala/App/Views/Planning/VentasEnCuotas24/VentaCobroSheet.swift:35-150`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:518-556`, `webapp/src/client/i18n/areas/cuotas.ts:1066`

### La web dice «Sin persona» en una venta que sí tiene comprador (PAGO-09, media)

- **En el iPhone:** Muestra el nombre en la fila («iPhone 13 · Diego») y en «Comprador».
- **En la web:** La fila sale sin nombre y el detalle dice «Sin persona».
- **Ejemplo, y prueba de cierre:** Venta a Diego por S/ 1,800 en 6 cuotas. App: «Comprador: Diego». Web: «Comprador: Sin persona».
- **Arreglo:** Dar el nombre desde el servidor: la lista de grupos que usa Cuotas excluye justo a las personas, así que nunca lo encuentra.
- **Nota:** Brecha del 17-dic que sigue abierta.
- **Código iPhone:** `Yala/App/Views/Planning/VentasEnCuotas24/VentasCuotasSection.swift:169-172`, `Yala/App/Views/Planning/VentasEnCuotas24/VentaCuotasDetailView.swift:163-175`, `Yala/App/Views/Compartido/CompartidoPersonDetailView.swift:216`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:976-983`, `webapp/src/client/app/Cuotas.tsx:534`, `webapp/src/worker/groups.ts:351-352`, `webapp/src/client/app/Cuotas.tsx:979`, `webapp/src/worker/groups.ts:352`

### La sección «Por cobrar · ventas» no está en Planificados de la web (PAGO-70, media)

- **En el iPhone:** Arriba de Planificados, las ventas abiertas y «Te van a pagar S/ X por ventas en cuotas».
- **En la web:** La venta sale solo como un ingreso más de la lista.
- **Arreglo:** Añadir la sección o un enlace a Cuotas.
- **Nota:** En la app, además, la venta se repite en la lista de abajo aunque el código busca lo contrario: la lista se pinta con el cálculo de todos los pagos (Yala/App/Views/Planning/ScheduledPaymentsView.swift:125 y ScheduledPaymentsListView.swift:175). Deducido del código, sin verlo en pantalla.
- **Código iPhone:** `Yala/App/Views/Planning/VentasEnCuotas24/VentasCuotasSection.swift:231-292`, `Yala/App/Views/Planning/ScheduledPaymentsView.swift:54`
- **Código Web:** `webapp/src/client/app/Pagos.tsx:383-457`

### No se le puede recordar la cuota al comprador en la web (PAGO-71, baja)

- **En el iPhone:** «Recordarle» comparte un texto con la cuota y lo que falta.
- **En la web:** No existe.
- **Arreglo:** Botón para copiar o compartir el texto.
- **Código iPhone:** `Yala/App/Views/Planning/VentasEnCuotas24/VentaCuotasDetailView.swift:214-222`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:518-556`

### La fila de una venta sin cuota este mes muestra un monto en la web y ninguno en la app (PAGO-72, baja)

- **En el iPhone:** Solo hay monto si te pagan este mes; el avance va como «2 de 6» y «15 feb · faltan S/ 1,200».
- **En la web:** Siempre hay monto: «al mes» si no toca este mes; «Cuota 2 de 6» y «quedan … de …».
- **Arreglo:** Unificar.
- **Código iPhone:** `Yala/App/Views/Planning/VentasEnCuotas24/VentasCuotasSection.swift:134-213`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:213-228`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-855)

Los seis arreglos están en la web. La venta dice quién te compró y suma en la ficha de esa persona (Diego: S/ 100 de la cena y
S/ 1,500 de la venta son S/ 1,600). «Cobré» y «Una parte» piden monto y fecha: el dinero entra en la cuenta, llena la cuota y
retira o ajusta su pendiente de la Bandeja. Planificados abre con «Por cobrar · ventas» y «Recordarle» comparte o copia el texto.

- Cobrar necesita `webapp/supabase/web9_14_paridad_ventas.sql`. Sin aplicarla, la web dice que no está disponible y no escribe nada.
- La suma va en la ficha, con «Todos» o «Sin grupo»; la lista de personas no la incluye, igual que en el iPhone.

Pruebas: `webapp/test/paridad2-cuotas/` (`personas`, `ventas` y `pantallas`) y `sql/correr.sh`.
