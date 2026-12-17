---
id: 2026-12-15-lote-p09-grupos-buscar-e-invitar-por-correo
status: done
priority: medium
area: groups
created: 2026-12-15
updated: 2026-12-16
card: YAL-110
---

# Lote P09 · Grupos: buscar gastos dentro del grupo e invitar por correo

Card paraguas: [YAL-110](https://linear.app/yala-pe/issue/YAL-110). Cubre YAL-13 (buscar dentro de un grupo) y YAL-40
(invitar por correo). Ticket previo de la búsqueda: `tickets/backlog/groups-in-group-search.md`.

Las decisiones del arranque están en el Paso 0 del encargo (`encargos/lanzados/2026-12-16-lote-p09-…`) y viajan al PR.

## Cierre (2026-12-16)

**Qué se hizo.** Buscar dentro de un grupo (YAL-13): en el detalle de un grupo, tirar de la lista hacia abajo enseña un
campo que filtra los gastos por descripción, por quién pagó o recibió y por importe en la divisa de cada gasto, con o sin
separadores y símbolo («240», «240,00», «S/ 240»). Sin red busca en lo local. Vacío propio cuando nada coincide. Textos en
la tabla `GruposBuscarInvitar` (16 idiomas). Invitar por correo (YAL-40): no se construyó; exige que el servidor envíe
correos. Maqueta con tres opciones en `docs/propuestas/grupos-invitar-por-correo/` y card en «Espera decisión» (recomendada B).

**Capturas.** Claro y oscuro, en reposo, por pagador, por importe y sin resultados:
`~/Claude/entregas/2026-12-16-lote-p09-grupos-buscar-e-invitar-por-correo/evidencia/`.
Artifact: https://claude.ai/artifact/AEZbDgtHySTpAXny8n7Fsd

**Pruebas.** `YalaTests/GruposBuscarInvitar/BuscarEnGrupoTests` (14 casos) y
`YalaUITests/GruposBuscarInvitar/BuscarEnGrupoUITests` (claro y oscuro).

**Decidido sin consultar.**
- El buscador copia el molde de «Buscar en Registros» (campo dentro del scroll que asoma al tirar), no `.searchable`:
  la barra del sistema salta al volver a la página, y Grupos ya tiene prohibido el cajón automático.
- El importe se compara en la divisa de cada gasto, sin convertir.
- Solo en el detalle de un grupo; Compartido (detalle de persona) no lo lleva.
- Categoría queda fuera: la fila del grupo solo enseña su icono, no el nombre, y buscar por un texto que no se ve confunde.
- YAL-40 a decisión con la opción B recomendada.
