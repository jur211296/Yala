---
id: 2026-12-14-chip-avisos-fuera-de-pantalla-en-se
status: backlog
priority: low
area: inbox
created: 2026-12-14
updated: 2026-12-14
card: YAL-436
source: Medido al construir el chip Avisos (YAL-431, 14-dic-2026).
---
# En el iPhone SE con texto grande, el chip «Avisos» queda fuera de la pantalla

Card: [YAL-436](https://linear.app/yala-pe/issue/YAL-436/bandeja-en-el-iphone-se-con-texto-grande-el-chip-avisos-queda-fuera-de).

## Qué pasa (medido en el simulador, iPhone SE 3.ª gen., iOS 27.2)

Con «De tu IA» encendido, la Bandeja tiene cuatro chips: Pendientes · De tu IA · Avisos · Archivados. La fila se
desliza de lado (`InboxView.filterChips`).

- **Texto XXXL**: Avisos empieza en x=382 de 375 pt. Queda entero fuera, con su número de sin leer.
- **Tamaño normal**: Avisos asoma 60 de sus 119 pt; el número no se ve.

Antes del chip, los avisos sin leer salían encima de la lista de Pendientes y se veían siempre. Ahora, en ese caso,
nada en pantalla dice que hay avisos sin leer hasta deslizar la fila. Las maquetas aceptaban la fila deslizable
(«en un iPhone pequeño Archivados queda medio fuera y se llega deslizando»), pero no miraron el texto grande.

## Qué hay que decidir

¿Se deja así, o se hace que Avisos se vea siempre? Una forma: cuando los chips no caben, los no elegidos solo con icono
y número. Pide maqueta antes de construir.

## Hecho cuando

Jürgen decide; si cambia algo, con capturas en el SE a tamaño normal y XXXL.
