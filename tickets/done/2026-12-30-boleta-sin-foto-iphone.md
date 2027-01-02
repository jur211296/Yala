---
id: 2026-12-30-boleta-sin-foto-iphone
status: done
priority: medium
area: "app, dividir-boleta"
created: 2026-12-30
updated: 2027-01-01
card: YAL-942
source: "Paridad app y web (NUEVO-58). Opción A de Jürgen, 30-dic-2026."
---

# Dividir una boleta sin foto en el iPhone: foto, dictar o escribir

**Qué cambia.** Al abrir «Dividir una boleta» se elige entre Foto, Dictar y Escribir, también desde Grupos. Los tres
caminos llegan a la misma lista, con la misma revisión y el mismo reparto.

- **Dictar:** se dice la boleta entera; el texto queda a la vista para corregirlo y Yala arma las líneas al tocar «Repartir».
  Usa la transcripción y la lectura de recibos que ya había.
- **Escribir:** la lista empieza vacía y las líneas se agregan una por una. No usa IA.
- **En la lista, para los tres:** «Agregar línea» (sirve para lo que la foto no leyó), corregir nombre y monto tocando la
  línea, borrarla y elegir la moneda. Cambiar la moneda no convierte los montos.
- El total es la suma de las líneas y lo de cada uno cuadra al céntimo.

**Fuera.** «Desde un recibo» de Grupos tiene su propio flujo (`GroupCaptureModel`) y no cambia.

**Sin medir.** La lectura de una boleta dictada con el modelo de IA real y el micrófono: las pruebas los imitan.

**Pruebas.** `YalaTests/BoletaSinFotoIphone/`, `YalaUITests/BoletaSinFotoIphone/`. Capturas: `capturas/boleta-sin-foto-iphone/`.
