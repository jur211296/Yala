---
id: 2026-12-22-build7-lote3-presencia-mascota
status: done
priority: medium
area: mascota
created: 2026-12-22
updated: 2026-12-22
card: YAL-679
source: comentarios de Jürgen del 21-dic-2026 sobre la build 7 de 2.4 (paraguas YAL-676).
---

# La mascota en Salud financiera, dentro de Grupos y en el resumen con IA de Estadísticas

## Qué cambia para quien usa la app

- **Tu salud financiera:** la Gota dice el consejo de la cabecera y presenta «Para mejorar esta parte». En la fila de
  Yala IA y en las sugerencias («Por dónde empezar», cobros que se repiten) va en chico, en el sitio del icono.
- **Dentro de un grupo:** en Gastos dice cuántos hay; en Saldos, cuántos pagos faltan para quedar a mano; en
  Estadísticas, la categoría con más gasto. Sin nombres ni montos.
- **Con el grupo en cero:** «Cuentas claras» sale una vez, como antes; después dice «Por ahora no hay nada que saldar.».
- **Estadísticas › Tendencias y Distribución:** el resumen con IA ya escrito lo dice la Gota, en el mismo globo que
  «Analizando…».
- **Con la mascota apagada** (Ajustes › Yala IA, entera o por sitio), todo queda como estaba.

## Cómo está hecho

- `GotaConGlobo` envuelve en el globo lo que la pantalla ya pintaba y recibe la vista de siempre como `sinGota`, que
  sale con la mascota apagada o cuando el texto de accesibilidad no le deja sitio.
- `MascotaDentroDeGrupo` decide la frase del grupo; sus textos van en `MascotaDentroDeGrupo.strings` (16 idiomas).

## Lo que queda fuera

- La tarjeta de Tendencias y Distribución antes de generar el resumen, y la de quien no tiene Pro.
- El detalle de una persona en Compartido, que usa las mismas vistas de grupo.
