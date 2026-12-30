---
id: 2026-12-29-paridad-estadisticas-resumen-2
status: done
priority: medium
area: "web, statistics"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Estadisticas.tsx
  - webapp/src/client/app/panel/InsightsIA.tsx
  - webapp/src/client/i18n/areas/estadisticas.ts
  - webapp/src/worker/lecturas/estadisticas.ts
  - webapp/src/worker/lecturas/hormiga.ts
---
# Paridad app y web: Estadísticas: el Resumen completo (2 de 2)

**Qué gana la persona.** «Tu mes en pocas palabras», observaciones, día de más gasto y tope para gastos hormiga.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-estadisticas-resumen-2`: ahí está cada diferencia con su captura.

## Arreglos

### Faltan las Observaciones, el resumen con IA y el dato curioso (EST-15, media)

- **En el iPhone:** Resumen tiene «Detalle» y «Observaciones». Gratis salen hasta dos observaciones por reglas; con Pro, el «Resumen con IA», sus tarjetas y un dato curioso, con el tono y el enfoque que elegiste.
- **En la web:** Resumen no tiene observaciones ni dato curioso. El análisis con IA del Panel se pide a mano y hoy está apagado en producción.
- **Arreglo:** Llevar las observaciones por reglas a Resumen y ofrecer ahí el mismo análisis del Panel.
- **Nota:** La IA necesita Pro en los dos lados.
- **Código iPhone:** `Yala/App/Views/Statistics/InsightsTabView.swift:246`, `Yala/App/Views/Statistics/InsightsTabView.swift:320`, `Yala/App/Views/Statistics/InsightsTabView.swift:421`, `Yala/App/Views/Statistics/InsightsTabView.swift:1143`, `Yala/App/Views/Statistics/InsightsTabView.swift:1175`
- **Código Web:** `webapp/src/client/app/Estadisticas.tsx:221-286`, `webapp/src/client/app/Panel.tsx:313`

### «Para decidir hoy» avisa de cosas distintas (EST-16, media)

- **En el iPhone:** Hasta tres avisos, en este orden: presupuesto pasado, presupuesto al 90 %, pagos que faltan, presupuesto al 80 % y gasto diario que subió 5 % o más. Dice cuánto te queda por día.
- **En la web:** Como mucho dos: un presupuesto (al 80 % o más) y los pagos que faltan. No avisa del gasto diario ni dice cuánto queda por día.
- **Ejemplo, y prueba de cierre:** Dos presupuestos pasados y el gasto diario 20 % arriba: la app enseña tres avisos; la web, solo el presupuesto que más se pasó.
- **Arreglo:** Llevar ResumenDecidirLogic a la web con sus tres avisos, el orden y el importe por día.
- **Código iPhone:** `Yala/App/Views/Statistics/InsightsTabView.swift:430-452`, `Yala/App/Logic/ResumenOpcionB/ResumenOpcionBLogic.swift:59`
- **Código Web:** `webapp/src/client/app/Estadisticas.tsx:139-170`

### Gastos hormiga: falta «Ponerle un tope» y «A este ritmo cierras el mes en…» (EST-17, media)

- **En el iPhone:** La tarjeta estima el cierre («A este ritmo cierras el mes en S/ 410») y tiene «Ponerle un tope», que abre un presupuesto nuevo.
- **En la web:** No hay botón para poner un tope. La estimación mensual solo sale en períodos de más de 31 días.
- **Ejemplo, y prueba de cierre:** S/ 140 en hormiga al día 15 de un mes de 30: la app dice «A este ritmo cierras el mes en S/ 280»; la web no dice nada.
- **Arreglo:** Añadir el ritmo del mes en curso y un botón que abra Nuevo presupuesto.
- **Nota:** El ritmo es brecha vieja del 17-dic.
- **Código iPhone:** `Yala/App/Views/Statistics/InsightsTabView.swift:748`, `Yala/App/Views/Statistics/InsightsTabView.swift:836-840`, `Yala/Resources/es.lproj/InsightsResumenOpcionB.strings:28`
- **Código Web:** `webapp/src/client/app/Estadisticas.tsx:182-195`, `webapp/src/worker/lecturas/hormiga.ts:82`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-874)

- **EST-15.** «Observaciones» en Resumen: dos por reglas, con el tono y el enfoque de la cuenta, y el análisis del Panel con su dato curioso si se pide. Falta la regla «tu grupo más costoso», que necesita los nombres de los grupos y solo saldría si no hay otras dos antes.
- **EST-16.** «Para decidir hoy» con hasta tres avisos, en el orden de la app, y lo que queda por día. Dos presupuestos pasados y el gasto diario 20 % arriba dan tres.
- **EST-17.** «A este ritmo cierras el mes en S/ 280» y «Ponerle un tope», que abre «Nuevo presupuesto».

Pruebas: `webapp/test/paridad3-estadisticas-resumen/`.
