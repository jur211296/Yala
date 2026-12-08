---
name: unitarias-no-en-el-se
description: En un iPhone SE recién creado, las unitarias (YalaTests) se cuelgan antes de conectar 3 de 3 veces, mientras que las de interfaz sí corren; las unitarias van en el iPhone 17 Pro
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "Unitarias en el 17 Pro, no en el SE"
---

Las unitarias de `YalaTests` se corren en el iPhone 17 Pro, nunca en un iPhone SE creado para la sesión. Las de interfaz del SE sí funcionan.

**Why:** el 2026-12-07 (lote de asistentes 2.4, en la Mini) hubo tres corridas de unitarias en un «iPhone SE (3rd generation)» recién creado. Las tres acabaron igual: «The test runner hung before establishing connection», exit 65 y 0 casos ejecutados. Ninguna de estas tres cosas lo arregló:
- lanzar la app a mano antes;
- `test-without-building`;
- esperar a que el simulador estuviera arrancado.

En el mismo SE, las clases de XCUITest pasaron a la primera. Las mismas 19 suites pasaron en el 17 Pro en 0,3 s. No se buscó la causa.

**How to apply:**
- Si el arreglo es del SE, compila una vez y corre las unitarias en el 17 Pro y la interfaz en el SE, apagando uno antes de encender el otro. No pierdas corridas reintentando las unitarias en el SE.
- Un «hung before establishing connection» con 0 casos es infraestructura, no un rojo. Ver [[ax-loaded-timeout-se-cura-reiniciando]].
- Esta hipótesis caduca: si cambia el runtime o Xcode, vuelve a comprobarla.
