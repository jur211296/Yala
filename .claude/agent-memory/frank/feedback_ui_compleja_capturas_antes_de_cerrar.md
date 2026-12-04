---
name: ui-compleja-capturas-antes-de-cerrar
description: En UI compleja, Jürgen aprueba sobre capturas del simulador antes del gate/PR, y suele pedir más aire que la maqueta
metadata:
  type: feedback
  indice: raiz
  titulo: "UI compleja: capturas antes de cerrar"
---

**Con UI compleja, mándale capturas del simulador (SendUserFile) y espera su «aprobado» antes del gate, el
commit y el PR**, aunque ya haya elegido propuesta en el lienzo. Elegir en el lienzo no es aprobar lo construido.

**Why:** el 2026-10-04 (gasto de grupo, propuesta B) eligió B en el lienzo y, con la B ya construida y el gate
corriendo, escribió «todo está muy apretado… muéstrame screenshots antes de avanzar, tendré que aprobar porque es
UI complejo». Pidió más aire: grupo y fecha más pequeños, pagador y reparto plegables. También vigiló que no se
perdiera una función existente al plegar («que no se pierdan las opciones rápidas»).

**How to apply:**
- Tras construir UI de varias secciones: capturas → AskUserQuestion «¿Apruebas?» → solo entonces gate/PR.
- Las maquetas del lienzo se ven más aireadas que el simulador real: compara con la captura, no con la maqueta.
- Al plegar u ocultar algo, enumera lo que estaba a la vista (atajos, avisos) y decide dónde queda. Ver
  [[disena-en-lienzo-antes-de-construir]].

**Vale también para un cambio visual «pequeño» que él mismo dictó (2026-11-24, Pagos planificados).** Pidió chips con
texto en vez de los tres botones redondos de vista; se construyeron, pasaron el gate y quedaron en auto-merge, y al
verlos dijo «Revierte los chips en texto, a los iconos a la derecha, no me gusta como queda». Lo pedido en palabras no
es lo aprobado en pantalla: un cambio de aspecto de un control visible va con captura (SendUserFile) ANTES del
auto-merge, también en semi. El resto del lote (íconos, hueco, texto) sí lo dio por bueno.

**Y un cambio que mueve la acción principal de varias pantallas pide el antes/después de TODAS (2026-12-02, variante B
del flotante).** Con el «+» decidido en el análisis y las respuestas dadas, pidió a mitad de construcción: «Al terminar
quiero verificar los antes y después de todas las páginas que tienen el FAB». ⇒ cuando un cambio toca un patrón común a
varias pantallas, la tira de capturas cubre cada una (arriba, desplazada y con el menú abierto si cambió), con la build
base como «antes», y el auto-merge espera su sí.
