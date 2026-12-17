---
name: probar-yala-web-tambien-en-webkit
description: Un recorrido de Yala web en verde en Chromium puede fallar en Safari (foco y tabulador); Playwright WebKit se baja al scratchpad en segundos y el mismo guion vale
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: Yala web se prueba también en WebKit
---

El 2026-12-16 el recorrido del lote de navegación dio 98 de 98 en Chromium y 8 fallos en WebKit: Safari no da el foco a un
botón al pulsarlo y su tabulador se salta botones y enlaces.

**Cómo:** `PLAYWRIGHT_BROWSERS_PATH=<scratchpad>/br npx playwright-core install webkit`, y en el guion `webkit.launch()` en vez
de `chromium.launch(...)`. Para llegar a un enlace con el teclado en Safari es Alt+Tab. El teclado del teléfono no sale en
ninguno de los dos: se simula cambiando `window.visualViewport`. Relacionado: [[verificar-html-y-pdf-con-chromium-de-playwright]].
