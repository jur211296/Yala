---
name: grabar-con-volumen-destapa-congelamientos
description: En un lote de rendimiento, conducir el flujo real en el simulador con miles de registros (semilla realista) antes de cerrar encontró un congelamiento de 29 s que ninguna prueba de servicio veía
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Grabar con volumen destapa congelamientos"
---

En un lote de rendimiento, el vídeo de evidencia no es un trámite del final: es la última medición. El 2026-12-16
(lote L30), con el gate ya sellado y verde, grabar «Seleccionar todo › Editar › Etiquetas» sobre los 2.332 registros de
`-uitest-seed realista` destapó que la hoja de etiquetas tardaba medio minuto en abrirse y 29 s por toque. Las pruebas
medían el servicio (aplicar el cambio), no la hoja que se abre antes.

**Why:** las pruebas unitarias del lote llamaban al ViewModel directamente y se saltaban la vista. La vista recalculaba
un O(n²) en cada pintado, y eso solo se ve conduciendo la pantalla con volumen.

**How to apply:** en un encargo de «miles de registros» o de rendimiento, conduce el flujo completo en el simulador con
`realista` (o `pesado`) ANTES de sellar el gate, no después. Si algo se queda quieto, mira la CPU de la app
(`ps -o %cpu -p <pid>`) y cronometra hasta que baje del 20 %. Así el arreglo entra en la misma pasada del gate y no
obliga a repetirlo (aquí costó repetir builds, unitarias e interfaz, unas 1,5 h).
