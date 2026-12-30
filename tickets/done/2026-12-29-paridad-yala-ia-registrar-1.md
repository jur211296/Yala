---
id: 2026-12-29-paridad-yala-ia-registrar-1
status: done
priority: medium
area: "web, inbox"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/ChatIA.tsx
  - webapp/src/client/app/apuntar/CapturaIA.tsx
  - webapp/src/worker/ia.ts
---
# Paridad app y web: Yala IA: apuntar y crear desde el chat (1 de 2)

**Qué gana la persona.** «Almuerzo 25» deja una tarjeta lista para guardar, como en el iPhone.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-yala-ia-registrar-1`: ahí está cada diferencia con su captura.

## Arreglos

### En la web no se puede apuntar un gasto desde el chat (BAN-08, media)

- **En el iPhone:** Escribes «Taxi 18 y café 9» y salen tarjetas para revisar, corregir y guardar, también todas a la vez con «Guardar los 2». Si no está claro, pregunta si quieres registrar o solo preguntar.
- **En la web:** El chat solo responde preguntas; una frase así no crea ningún registro.
- **Ejemplo, y prueba de cierre:** «Almuerzo 25» en la app deja una tarjeta lista para guardar; en la web solo llega un texto.
- **Arreglo:** En la web: detectar que la frase es un gasto y enseñar en el chat las mismas tarjetas que ya usa Nuevo registro con IA.
- **Nota:** La web sí lee texto, foto y voz con IA desde Nuevo registro (apuntar/CapturaIA.tsx).
- **Código iPhone:** `Yala/App/Views/Chat/ChatTransactionDraftCard.swift:12`, `Yala/App/Views/Chat/ChatAttachmentsView.swift:71`, `Yala/App/Views/Chat/ChatAttachmentsView.swift:150`, `Yala/Services/ChatAssistantService.swift:265`
- **Código Web:** `webapp/src/client/app/ChatIA.tsx:172`, `webapp/src/worker/ia.ts:363`

### La web no crea cosas paso a paso desde el chat (BAN-41, media)

- **En el iPhone:** «Quiero crear algo» arma, con preguntas, una cuenta, una categoría, un presupuesto, un pago planificado, un favorito o un grupo; también una deuda de antes o un gasto de grupo.
- **En la web:** El chat no crea nada.
- **Ejemplo, y prueba de cierre:** «Crea un presupuesto de 600 para comida al mes»: la app lo prepara y tú confirmas; la web no puede.
- **Arreglo:** En la web: reconocer la petición y abrir el formulario correspondiente ya relleno.
- **Nota:** Todo eso se crea en la web desde sus formularios.
- **Código iPhone:** `Yala/Services/Chat/Guiados/ChatGuidedFlow.swift:18`, `Yala/App/Views/Chat/Inicio/ChatInicioLogic.swift:93`, `Yala/App/ViewModels/ChatAssistantViewModel.swift:1346`
- **Código Web:** `webapp/src/client/app/ChatIA.tsx:172`, `webapp/src/worker/ia.ts:363`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-30 (YAL-861). Pruebas en `webapp/test/paridad2-yala-ia/`.

- **BAN-08** «Almuerzo 25» en el chat abre la tarjeta para revisar y guardar; una frase puede traer varios gastos.
- **BAN-41** «Crea un presupuesto de 600 para comida al mes» abre el formulario relleno. También cuentas, pagos, favoritos, grupos, categorías y subcategorías. No se guarda nada sin confirmar.
