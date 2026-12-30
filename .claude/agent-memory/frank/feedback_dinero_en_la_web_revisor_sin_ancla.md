---
name: dinero-en-la-web-revisor-sin-ancla
description: Un cambio que mueve o borra dinero (borrar cuentas, convertir monedas) pide un revisor nuevo con la referencia iOS delante, aunque la checklist del gate no aplique; las pruebas propias no ven el orden ni dos pestañas a la vez
metadata:
  type: feedback
  indice: lecciones-de-codigo
  titulo: "Dinero en la web: revisor nuevo aunque el gate no lo pida"
---

Antes de commitear una operación de la web que mueve, borra o convierte dinero, un solo revisor con contexto limpio, la lista de
ficheros nuevos y los de iOS que imita, y la orden de reproducir cada hallazgo.

**Why:** en YAL-847 (29-dic-2026) la checklist del gate dijo «no aplica» (el diff es de `webapp/`), 2407 pruebas y 62 casos SQL
estaban en verde, y el revisor reprodujo cinco fallos: un saldo escrito en soles que se guardaba en dólares si fallaba el paso
siguiente, y dos pestañas que dejaban registros en una cuenta borrada. Los dos eran de ORDEN: guardar primero lo que no se deshace,
y leer antes de tomar el candado.

**How to apply:** en la hoja, lo reversible se guarda antes que lo irreversible. En SQL, el candado va antes de la primera lectura,
y se prueba con dos sesiones (`webapp/test/paridad2-cuentas/sql/correr.sh`).
