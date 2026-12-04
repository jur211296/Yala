---
name: rojo-en-tanda-compartido-no-se-reproduce
description: Las dos pruebas de Compartido que cayeron en tanda (anadirPersona, nuevoRegistro_botonCompartido) no se reproducen en seis corridas; qué se probó el 1-dic-2026
metadata:
  type: project
  indice: estado-del-trabajo
  titulo: "Rojo en tanda de Compartido no se reproduce"
---

El 1-dic-2026 se intentó reproducir el rojo «en tanda» de `CompartidoInvitarYEntradaUITests.test_anadirPersona…` y
`CompartidoGratisSinProUITests.test_nuevoRegistro_botonCompartido…` (cayeron en el gate del PR de Dividir una boleta, el
30-nov, en `waitForSettledLayout` tras escribir). **Seis corridas seguidas en verde** en la Mini: (1) primeras de la tanda
original, (2) con `AsistenteGrupoUITests` delante (el orden alfabético real), (3-4) con 14 y 20 quemadores de CPU (carga 66),
(5) tras teclear con `type_text` de XcodeBuildMCP, (6) con `HardwareKeyboardLastSeen = 1` forzado.

Lo único que tienen en común: en esa tanda de 53 casos eran **las dos únicas** que llaman `waitForSettledLayout`. La
sospecha que queda es el estado del simulador de esa sesión (la había conducido a mano), no las pruebas.

**Why:** cuesta ~20 min de interfaz descartar lo mismo otra vez.

**How to apply:** si vuelven a caer, mira primero el estado del teclado del simulador de ESA corrida y lanza las dos solas;
no repitas orden ni carga. Ojo: `type_text` de XcodeBuildMCP (1-dic) ya no deja `HardwareKeyboardLastSeen`, sale el
teclado en pantalla. Ver [[un-timeout-tapa-el-rojo-de-detras]].
