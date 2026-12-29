---
id: maquetas-drill-through-distribucion
status: done
priority: high
area: "statistics, panel"
created: 2026-12-29
updated: 2026-12-29
source: Encargo «Maquetas: explorar tus datos tocando la Distribución», card YAL-842 (https://linear.app/yala-pe/issue/YAL-842/maquetas-explorar-tus-datos-tocando-la-distribucion).
---
# Maquetas: explorar tus datos tocando la Distribución

Pedido de Jürgen del 29-dic-2026: en el Panel tocar filtra y en Distribución lleva a otra página que no sirve de mucho.

- **Artifact:** https://claude.ai/artifact/4c8ZTcDsdoCeWzZhrceuQ7. Copia y capturas en `docs/propuestas/2026-12-29-drill-through-distribucion/`.
- **Recomendada:** A, «Baja en el sitio». La tarjeta tocada pasa al nivel siguiente, filtra toda la app y deja una ruta arriba.
- **Las otras:** B, «Filtro cruzado», y C, «Hoja para explorar».
- **Para construirla:** `tickets/backlog/implementar-drill-through-distribucion.md`. Espera el voto; no está encolado.

## Qué se entregó

- Una maqueta que funciona, en claro y oscuro: Panel, Resumen, Tendencias, Distribución (con flujo de dinero) y Registros,
  con las tres propuestas y los casos difíciles. Sus cifras son las de la siembra `realista`, iguales a las de las capturas.
- 13 capturas nuevas de la 2.4 y 11 referencias de Mobbin con su enlace.

## Encontrado

- YAL-846: con una categoría filtrada, Necesidades compara contra todo el mes anterior (-62.9% en vez de +16.6%) y la cifra
  de Distribución no baja.
- «Dónde gastas» del Panel no sigue el filtro de categoría. Va dentro del ticket de construcción.

## Lección

`CODE_SIGNING_ALLOWED=NO` deja la app sin permisos de iCloud y se cierra al abrir en el simulador (`CKContainer`): para
capturar, se compila con la firma normal.
