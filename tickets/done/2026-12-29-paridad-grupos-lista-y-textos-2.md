---
id: 2026-12-29-paridad-grupos-lista-y-textos-2
status: done
priority: low
area: "web, groups"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/GrupoGestion.tsx
  - webapp/src/client/app/Grupos.tsx
  - webapp/src/client/app/grupos-detalle.css
  - webapp/src/worker/groups.ts
---
# Paridad app y web: Grupos: la lista, buscar y los nombres (2 de 2)

**Qué gana la persona.** Mismo orden, mismos datos por fila y los mismos nombres.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-grupos-lista-y-textos-2`: ahí está cada diferencia con su captura.

## Arreglos

### La fila de un grupo dice menos en la web (GRU-38, baja)

- **En el iPhone:** «Le debes a Ana», «Bruno te debe», cuántos más y las solicitudes por aprobar.
- **En la web:** Número de personas y cuánto debes o te deben, sin nombres ni solicitudes.
- **Ejemplo, y prueba de cierre:** Dos personas piden entrar: en la web no te enteras hasta abrir el grupo.
- **Arreglo:** Enseñar a quién se debe y las solicitudes pendientes en la fila.
- **Código iPhone:** `Yala/App/Views/Groups/GroupCardView.swift:63`, `Yala/App/Views/Groups/GroupCardView.swift:146`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:147`

### Íconos y colores para un grupo (GRU-41, baja)

- **En el iPhone:** Más de cien íconos por temas, 15 colores y un color propio.
- **En la web:** 16 íconos y 15 colores.
- **Ejemplo, y prueba de cierre:** Un grupo con color propio: en la web no se puede elegir.
- **Arreglo:** Ampliar la lista de íconos y añadir color propio.
- **Código iPhone:** `Yala/App/Views/Shared/IconColorPickerSheet.swift:57`, `Yala/App/Views/Shared/IconColorPickerSheet.swift:71`
- **Código Web:** `webapp/src/client/app/GrupoGestion.tsx:29`, `webapp/src/client/app/GrupoGestion.tsx:49`

### El ícono de un gasto sin categoría cambia (GRU-60, baja)

- **En el iPhone:** Un ícono según el tipo de reparto.
- **En la web:** El mismo ícono para todos.
- **Ejemplo, y prueba de cierre:** Un gasto por porcentaje y otro a partes iguales se ven igual en la web.
- **Arreglo:** Usar los íconos por tipo de reparto.
- **Código iPhone:** `Yala/App/Views/Groups/GroupRecordsView.swift:490`, `Yala/App/Views/Groups/GroupRecordsView.swift:509`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:668`

### El monto «te deben» se lee peor en la fila abierta (GRU-64, baja)

- **En el iPhone:** Los montos van en el color del texto.
- **En la web:** Verde sobre fondo lila con contraste 4.44, por debajo del mínimo de 4,5.
- **Ejemplo, y prueba de cierre:** En ordenador, tema claro, con un grupo abierto que te debe dinero.
- **Arreglo:** Oscurecer un poco el verde sobre la fila elegida.
- **Nota:** La cifra 4.44 viene de tickets/backlog/2026-12-28-web-repaso-final-detalles.md; el estilo sigue igual hoy.
- **Código iPhone:** `Yala/App/Views/Groups/GroupCardView.swift:63`
- **Código Web:** `webapp/src/client/app/grupos-detalle.css:75`, `webapp/src/client/app/Grupos.tsx:218`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-30 (YAL-879). Pruebas en `webapp/test/paridad3-grupos-lista/`.

- **GRU-38** La fila dice «Le debes a Ana» o «Bruno te debe» con su importe, «y N más», cuántos miembros hay y las solicitudes por aprobar.
- **GRU-41** El grupo se elige entre los mismos íconos de la app, por temas, y admite un color propio.
- **GRU-60** Un gasto sin categoría lleva el ícono de su tipo de reparto: partes iguales, porcentaje, monto exacto o por partes.
- **GRU-64** El verde sobre la fila elegida pasa de 4,44 a más de 4,5 de contraste.
