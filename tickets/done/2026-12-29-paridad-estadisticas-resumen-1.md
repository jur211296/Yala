---
id: 2026-12-29-paridad-estadisticas-resumen-1
status: done
priority: medium
area: "web, statistics"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/estadisticas/Distribucion.tsx
  - webapp/src/client/app/estadisticas/Tendencias.tsx
  - webapp/src/client/i18n/areas/estadisticas-vistas.ts
  - webapp/src/client/i18n/areas/tendencias.ts
  - webapp/src/worker/lecturas/estadisticas.ts
  - webapp/src/worker/lecturas/tendencias.ts
---
# Paridad app y web: Estadísticas: el Resumen completo (1 de 2)

**Qué gana la persona.** «Tu mes en pocas palabras», observaciones, día de más gasto y tope para gastos hormiga.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-estadisticas-resumen-1`: ahí está cada diferencia con su captura.

## Arreglos

### Falta «Tu mes en pocas palabras» (EST-13, media)

- **En el iPhone:** Una tarjeta cuenta sin pedirlo lo principal: si el gasto subió o bajó, desde hace cuánto, qué parte de tus gastos cubrieron tus ingresos y tu día más caro. Es gratis; con Pro la redacta la IA sola y se puede «Actualizar».
- **En la web:** No hay resumen por reglas. El análisis con IA se pide a mano, es de Pro y hoy está apagado en producción.
- **Arreglo:** Portar las reglas de frases de Tendencias y dejar la IA como mejora.
- **Código iPhone:** `Yala/App/Views/Statistics/TrendsTabView.swift:757`, `Yala/App/Views/Statistics/TrendsTabView.swift:1065-1127`, `Yala/App/Views/Statistics/TrendsTabView.swift:918`
- **Código Web:** `webapp/src/client/app/estadisticas/Tendencias.tsx:129`, `webapp/src/client/app/panel/InsightsIA.tsx:208`

### Falta «Tu mes de un vistazo» (EST-14, media)

- **En el iPhone:** Una tarjeta dice en qué se concentra tu gasto, qué categoría es nueva y cuál subió o bajó más. Con Pro la redacta la IA.
- **En la web:** Solo sale una frase de la Gota si una subcategoría pesa 25 % o más, y no hay IA.
- **Arreglo:** Portar las reglas de DistributionInsightLogic a la tarjeta de la Gota.
- **Código iPhone:** `Yala/App/Views/Statistics/CategoriesTabView.swift:1193`, `Yala/App/Views/Statistics/CategoriesTabView.swift:1414-1427`
- **Código Web:** `webapp/src/client/app/estadisticas/Distribucion.tsx:286-296`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-874)

- **EST-13.** «Tu mes en pocas palabras» en Tendencias, por reglas y para todos: racha, comparación, ingresos frente a gastos y día más caro. Con cinco movimientos o más.
- **EST-14.** «Tu mes de un vistazo» en Distribución, con las seis reglas de la app, en la tarjeta de la Gota.

En las dos, Yala IA redacta el resumen si se le pide.

Pruebas: `webapp/test/paridad3-estadisticas-resumen/`.
