---
id: 2026-12-29-paridad-bandeja-varios-y-deshacer-2
status: done
priority: medium
area: "web, inbox"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Bandeja.tsx
  - webapp/src/client/app/BandejaDetalle.tsx
  - webapp/src/client/app/bandejaMotor.ts
  - webapp/src/client/i18n/areas/bandeja.ts
  - webapp/src/worker/escrituraBandeja.ts
  - webapp/src/worker/lecturas/bandeja.ts
---
# Paridad app y web: Bandeja: varios a la vez y deshacer (2 de 2)

**Qué gana la persona.** Eliges varios, deshaces un descarte y lo haces recurrente.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-bandeja-varios-y-deshacer-2`: ahí está cada diferencia con su captura.

## Arreglos

### Falta «Guardar y hacer recurrente» en la web (BAN-18, media)

- **En el iPhone:** Guarda el pendiente y abre el pago planificado ya relleno.
- **En la web:** No existe.
- **Arreglo:** En la web: la opción en el detalle, abriendo Nuevo pago relleno.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:565`
- **Código Web:** `(sin equivalente) webapp/src/client/app/BandejaDetalle.tsx:389`

### Al descartar, la app deja deshacer; la web pide confirmar (BAN-13, baja)

- **En el iPhone:** Descarta al momento y ofrece «Deshacer» unos segundos.
- **En la web:** Pide un segundo toque antes y después ya no se puede deshacer.
- **Arreglo:** En la web: aviso con «Deshacer», apoyado en «Volver a pendientes».
- **Nota:** Depende de BAN-05.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxView.swift:1365`
- **Código Web:** `webapp/src/client/app/BandejaDetalle.tsx:475`

### La web enseña como mucho 200 pendientes y 200 archivados (BAN-24, baja)

- **En el iPhone:** Enseña todos los pendientes y los 500 resueltos más recientes.
- **En la web:** Lee 200 y 200, y avisa de que solo salen los más recientes.
- **Ejemplo, y prueba de cierre:** Con 260 pendientes, la app dice 260 y la web lista 200.
- **Arreglo:** En la web: cargar más al llegar al final.
- **Código iPhone:** `Yala/App/ViewModels/InboxViewModel.swift:58`, `Yala/App/ViewModels/InboxViewModel.swift:320`
- **Código Web:** `webapp/src/worker/lecturas/bandeja.ts:38`, `webapp/src/client/app/Bandeja.tsx:317`

### El guardado en lote dice menos cosas en la web (BAN-25, baja)

- **En el iPhone:** «Guardar los 5 listos»; después resume el total en dinero, lo que falta y cuántos dejó por posible duplicado. Con una cuenta archivada se detiene y lo explica.
- **En la web:** «Guardar los completos», sin número; después solo «5 registros guardados». Los de una cuenta archivada se saltan sin decirlo.
- **Arreglo:** En la web: poner el número en el botón y el resumen con total y lo que se quedó.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxView.swift:1419`, `Yala/Resources/es.lproj/Localizable.strings:7106`
- **Código Web:** `webapp/src/client/app/Bandeja.tsx:263`, `webapp/src/client/app/bandejaMotor.ts:103`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-877)

- **BAN-18:** «Guardar y hacer recurrente» guarda y abre la hoja del pago ya rellena.
- **BAN-13:** descartar va al momento, con «Deshacer» durante 8 segundos. Si la nube no deja devolver, sigue pidiendo confirmación.
- **BAN-24:** el número es siempre el total real y la lista carga de 200 en 200 (260 de 260); Archivados llega a 500, como la app.
- **BAN-25:** «Guardar los 13», resumen con el total, lo que falta, los parecidos y la cuenta archivada explicada.

Pruebas: `webapp/test/paridad3-bandeja/`. Capturas: `capturas/2026-12-30-paridad3-bandeja/`.
