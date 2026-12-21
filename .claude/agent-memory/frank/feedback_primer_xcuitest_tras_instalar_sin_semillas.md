---
name: primer-xcuitest-tras-instalar-sin-semillas
description: Un «uitest_ready ausente» en la PRIMERA prueba de una tanda puede ser el simulador reinstalando la app, no la app — mirar la grabación del xcresult y repetir a mano antes de creerlo
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "Primer XCUITest tras instalar: sin semillas"
---

Si la primera prueba de una tanda cae con «uitest_ready ausente», la app puede estar viva y en la Bienvenida: arrancó como instalación nueva.

**Why:** 21-dic-2026, barrido de la build 7. El registro mostró a Yala reinstalándose en el mismo segundo del lanzamiento y sin rastro de la siembra; las 33 siguientes pasaron y a mano salió 3 de 3. Que perdió los argumentos es inferido.

**How to apply:** `xcresulttool export attachments --test-id "Clase/test()"` trae la grabación (`--only-failures` salió vacío). Tira de fotogramas con ffmpeg, y el mismo lanzamiento a mano con `simctl launch`. Relacionada: [[ax-loaded-timeout-se-cura-reiniciando]].
