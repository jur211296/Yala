---
id: 2026-12-29-paridad-bandeja-aprender-y-avisos-1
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
  - webapp/src/worker/escrituraBandeja.ts
  - webapp/src/worker/lecturas/bandeja.ts
---
# Paridad app y web: Bandeja: aprende y avisa (1 de 2)

**Qué gana la persona.** Aprende de cada comercio, enseña lo que viene y explica lo que sugirió la IA.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-bandeja-aprender-y-avisos-1`: ahí está cada diferencia con su captura.

## Arreglos

### La app aprende la categoría y la cuenta de cada comercio; la web solo propone categorías (BAN-19, media)

- **En el iPhone:** Al abrir o escribir la descripción rellena categoría y cuenta con lo que ya usaste, sugiere descripciones y recuerda tus correcciones.
- **En la web:** Propone hasta tres categorías por nombre si falta la categoría. No rellena la cuenta y lo que corriges no se lo enseña a la app.
- **Arreglo:** En la web: proponer también la cuenta y guardar la corrección para el iPhone.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:1102`, `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:1790`, `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:717`
- **Código Web:** `webapp/src/client/app/bandejaMotor.ts:109`, `webapp/src/worker/escrituraBandeja.ts:17`

### La web no tiene el chip «Avisos» ni la franja «Por vencer» (BAN-20, media)

- **En el iPhone:** «Avisos» guarda 30 días de lo que Yala te avisó, y «Por vencer» enseña arriba los pagos próximos.
- **En la web:** Ninguno de los dos.
- **Arreglo:** Decidir si los avisos se suben a la nube; «Por vencer» se puede calcular ya en la web con los pagos planificados.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxView.swift:285`, `Yala/App/Views/Inbox/InboxView.swift:700`, `Yala/App/ViewModels/InboxViewModel.swift:19`
- **Código Web:** `webapp/src/client/app/Bandeja.tsx:226`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-877)

- **BAN-19:** la web propone también la cuenta (dos registros con ese nombre y los tres últimos en la misma) y, al guardar, la corrección queda aprendida para el iPhone. Pide el SQL `web9_26`; sin él, guardar funciona igual.
- **BAN-20:** hecha la franja «Por vencer» (vencidos, hoy y los próximos 3 días). El chip «Avisos» queda en `2026-12-30-bandeja-web-chip-avisos`: guardar en la nube el historial de avisos es una decisión de Jürgen que no está tomada.

Pruebas: `webapp/test/paridad3-bandeja/`. Capturas: `capturas/2026-12-30-paridad3-bandeja/`.
