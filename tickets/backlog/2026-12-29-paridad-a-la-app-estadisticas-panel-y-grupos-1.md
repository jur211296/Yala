---
id: 2026-12-29-paridad-a-la-app-estadisticas-panel-y-grupos-1
status: backlog
priority: medium
area: "app, statistics"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Views/Statistics/CategoriesTabView.swift
  - Yala/App/Views/Statistics/TrendsTabView.swift
---
# Paridad app y web: ¿Lo llevamos al iPhone? Estadísticas, Panel y grupos (1 de 4)

**Qué gana la persona.** Hoy solo en la web: qué movió tu gasto, seis meses por fila, «Recordar» y anular invitaciones.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-a-la-app-estadisticas-panel-y-grupos-1`: ahí está cada diferencia con su captura.

**Antes de empezar, Jürgen decide:**

- ¿Qué de la web quieres también en el iPhone? Recomendación: empezar por importar eligiendo columnas y por el gasto por comercio, que son las que más resuelven.

## Cómo quedó (2026-12-30, YAL-886)

- **EST-43, hecho.** «Comercios» y «Cuentas» están en Distribución › Detalle del iPhone, con las mismas sumas que la web.
  Código: `Yala/App/Logic/Paridad4GastoComercio/` y `Yala/App/Views/Statistics/DistribucionRepartoList.swift`. Capturas:
  `capturas/2026-12-30-paridad4-gasto-comercio/`.
- **EST-43, aplazado: qué pasa al tocar una fila.** La web abre sus registros; en el iPhone la fila no hace nada. Espera la
  propuesta que Jürgen elija entre A, B y D sobre tocar gráficas y filas (resaltar, filtrar o bajar de nivel).
- **EST-44 y EST-45, propuestos y sin código:** https://claude.ai/artifact/EKRhruvAsTkkou9nRifvNK. Recomendación: no llevar
  «Todo» a Distribución (opción 1) y pintar más fuerte los días caros en el calendario que Registros ya tiene (opción 1).

El ticket sigue en `backlog` hasta que Jürgen elija en esas dos.

## Arreglos

### Repartir por comercio y por cuenta (EST-43, media)

- **En el iPhone:** Distribución reparte por categoría, subcategoría y etiqueta.
- **En la web:** También por comercio y por cuenta; tocar uno abre sus registros.
- **Arreglo:** Llevar «Comercio» y «Cuenta» a la lista de la app.
- **Código iPhone:** `Yala/App/Views/Statistics/CategoriesTabView.swift:187`
- **Código Web:** `webapp/src/client/app/estadisticas/Distribucion.tsx:367`, `webapp/src/worker/lecturas/estadisticas.ts:245-253`

### Ver ingresos y gastos juntos en Distribución (EST-44, baja)

- **En el iPhone:** Se ve un lado: gastos o ingresos.
- **En la web:** «Todo» junta los dos en la misma lista.
- **Arreglo:** Decidir si interesa en la app; mezclar los dos lados puede confundir.
- **Código iPhone:** `Yala/App/Views/Statistics/CategoriesTabView.swift:850`
- **Código Web:** `webapp/src/client/app/estadisticas/Distribucion.tsx:38`, `webapp/src/worker/lecturas/estadisticas.ts:372`

### Calendario «Día a día» con lo gastado cada día (EST-45, media)

- **En el iPhone:** No está en Tendencias; Registros tiene una vista de calendario.
- **En la web:** Un calendario pinta más fuerte los días de más gasto y al tocar uno abre sus registros.
- **Arreglo:** Valorarlo para la app.
- **Código iPhone:** `Yala/App/Views/Statistics/TrendsTabView.swift:1156`, `Yala/App/Views/Statistics/RecordsTabView.swift:43`
- **Código Web:** `webapp/src/client/app/estadisticas/Tendencias.tsx:169`, `webapp/src/client/app/estadisticas/Tendencias.tsx:280-322`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.
