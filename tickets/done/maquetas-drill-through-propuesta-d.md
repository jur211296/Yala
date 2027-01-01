---
id: maquetas-drill-through-propuesta-d
status: done
priority: high
area: "statistics, panel"
created: 2026-12-31
updated: 2026-12-31
source: Encargo «Maquetas: propuesta D, resaltar lo que tocas y filtrar todo lo demás», card YAL-895 (https://linear.app/yala-pe/issue/YAL-895).
---
# Maquetas: propuesta D, resaltar lo que tocas y filtrar todo lo demás

Pedido de Jürgen del 29-dic-2026: una cuarta propuesta que junte A y B, en la misma maqueta interactiva.

- **Artifact:** https://claude.ai/artifact/4c8ZTcDsdoCeWzZhrceuQ7. **Falta publicar la D ahí** (31-dic): ese enlace sigue
  enseñando A, B y C. Se publica desde la Max cuando no tenga otra sesión de Yala ni de marketing.
- **Copia y capturas:** `docs/propuestas/2026-12-29-drill-through-distribucion/`.
- **Recomendada:** D, «Resalta y filtra». Antes era A.
- **Para construirla:** `tickets/backlog/implementar-drill-through-distribucion.md`. Espera el voto; no está encolado.

## Falta: publicar en el mismo enlace

Autorizada por Jürgen el 2026-12-31 a las 11:21: esta sesión corta se fija en la Max.

Una sesión corta en la Max, sin tocar el repo ni crear otro artifact:

1. Leer los votos (`db_list`, artifact `1d331b51-faee-4628-b0c8-0bf943170624`, colección `votos`) y anotar cuántos hay.
2. Publicar toda la carpeta de `origin/2.4` en ese artifact con `publish_files`, `mode: "replace"`: 13 capturas viejas ya no se usan.
3. Comprobar que se cambia entre A, B, C y D, que se puede votar por D y que los votos de antes siguen.

## Qué se entregó

- La D en Panel, Resumen, Tendencias, Distribución y Registros. La gráfica tocada sigue con su total, enciende lo elegido y
  dice nombre, monto y porcentaje; lo demás se filtra. Lo de dentro se abre justo debajo de lo tocado, hasta la compra.
- A, B y C siguen funcionando. La D está en la comparación, el recorrido y la votación.
- 16 capturas nuevas de la 2.4, 8 pantallas en claro y oscuro, y 8 referencias nuevas de Mobbin (19 en total).
- Revisada a 320, 375, 402 y 1440 px. Los 11 casos difíciles pasan en las cuatro propuestas, sin errores de la página.

## Encontrado

- YAL-846 sigue: con Alimentación, Necesidades dice -62.9% en vez de +16.6%, y Distribución deja S/ 10,114.00 viendo Restaurantes.
- La sección «Distribución» del Panel viene apagada de fábrica. Se decide al construir; está en el ticket.

## Lección

El artifact pertenece a la cuenta de Claude de la máquina que lo creó (la Max): desde la Mini no se lee ni se publica.
