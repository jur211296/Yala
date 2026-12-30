---
id: 2026-12-29-paridad-yala-ia-registrar-2
status: done
priority: medium
area: "web, inbox"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/ChatIA.tsx
  - webapp/src/client/i18n/areas/ia.ts
  - webapp/src/worker/ia.ts
---
# Paridad app y web: Yala IA: apuntar y crear desde el chat (2 de 2)

**Qué gana la persona.** «Almuerzo 25» deja una tarjeta lista para guardar, como en el iPhone.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-yala-ia-registrar-2`: ahí está cada diferencia con su captura.

## Arreglos

### La web no deja dictar en el chat (BAN-42, media)

- **En el iPhone:** Micrófono en la caja: dictas, revisas el texto y lo envías.
- **En la web:** Solo se escribe.
- **Arreglo:** En la web: el micrófono de Nuevo registro, volcando el texto en la caja.
- **Código iPhone:** `Yala/App/Views/Chat/ChatSheetView.swift:790`, `Yala/App/ViewModels/ChatAssistantViewModel.swift:624`
- **Código Web:** `webapp/src/client/app/ChatIA.tsx:309`

### La app y la web no responden con los mismos datos (BAN-46, media)

- **En el iPhone:** La IA recibe tus períodos, la historia mes a mes, patrones por día de la semana, gastos raros, tasas y lo que falta del mes ya calculado.
- **En la web:** La IA solo recibe divisa, fecha y zona, y busca lo demás en cuentas, categorías, movimientos, resúmenes, presupuestos y pagos; no tiene gastos raros ni patrones.
- **Ejemplo, y prueba de cierre:** «¿Qué día de la semana gasto más?»: la app lo tiene calculado; la web tendría que deducirlo de una lista de movimientos.
- **Arreglo:** En la web: mandar un resumen con las mismas cifras de Estadísticas que ya calcula el servidor.
- **Nota:** No se compararon respuestas reales. En la app, la búsqueda en la nube depende de un interruptor remoto y de un permiso.
- **Código iPhone:** `Yala/Services/Chat/FullFinancialContext.swift:15`, `Yala/Services/ChatAssistantService.swift:513`
- **Código Web:** `webapp/src/worker/ia.ts:363`, `gateway/src/ai/explore/tools.ts:41`

### La web no tiene «Cómo pedirle cosas» ni «Temas de conversación» (BAN-45, baja)

- **En el iPhone:** Ejemplos buenos y malos para anotar, preguntar y crear, y temas hechos con tus categorías, presupuestos y pagos.
- **En la web:** Solo preguntas sugeridas encima de la caja.
- **Arreglo:** En la web: la hoja de ejemplos de «Preguntar» y los temas.
- **Código iPhone:** `Yala/App/Views/Chat/ChatSheetView.swift:265`, `Yala/App/Views/Chat/ChatSheetView.swift:773`, `Yala/App/Views/Chat/ComoPedir24/ComoPedir24Sheet.swift:16`, `Yala/App/Views/Chat/ChatTopicsSheet.swift:33`
- **Código Web:** `webapp/src/client/app/ChatIA.tsx:300`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-30 (YAL-861). Pruebas en `webapp/test/paridad2-yala-ia/`.

- **BAN-42** El chat se puede dictar.
- **BAN-46** El resumen de Estadísticas recibe las cifras ya calculadas, y la IA solo las redacta.
- **BAN-45** «Cómo pedirle cosas» y «Temas» están junto a la caja de escribir, con ejemplos en los 16 idiomas.
