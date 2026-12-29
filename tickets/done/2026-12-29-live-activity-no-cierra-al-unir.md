---
id: 2026-12-29-live-activity-no-cierra-al-unir
status: done
priority: high
area: "live-activities, bandeja, nube"
created: 2026-12-29
updated: 2026-12-29
card: YAL-833
source: "reporte de Jürgen, 29-dic-2026, TestFlight 2.4"
---

# La tarjeta del gasto se quedaba en la pantalla bloqueada tras unirlo y guardarlo como compartido

Un pago llegó por Apple Pay y por el correo del banco. Jürgen los unió con «Es el mismo» y lo guardó como gasto compartido;
la tarjeta «Registramos tu gasto» siguió ahí con «Aprobar en Yala».

## Causa

La tarjeta se apunta con la fecha de creación exacta del pendiente. Con los datos en la nube, el pendiente sube y su propio
cambio vuelve a bajar con la fecha recortada a milisegundos. Con otra fecha, Yala ya no sabía qué tarjeta era suya: ni la
cerraba, ni cancelaba su aviso de respaldo, ni avisaba al servidor. Pasaba igual al guardar normal, descartar y borrar.

## Resolución

- El pendiente conserva su fecha exacta cuando lo que baja es la misma al milisegundo (`EntityApplyMap`, solo la Bandeja).
- El cierre de tarjetas reconoce además los pendientes que ya la habían perdido (`LiveActivities24CierreBandejaLogica`).
- Servidor sin cambios.

Pruebas: `YalaTests/LiveActivityUnirCompartido/`, con el motor de sincronización real y los siete caminos que resuelven un
pendiente.

En el simulador (iPhone 17 Pro, iOS 27.2), con una tarjeta de Apple Pay de verdad y la fecha del pendiente recortada a mano en el
almacén como la deja la nube: al descartarlo, con el código anterior la tarjeta seguía en la pantalla bloqueada y con el arreglo se
va. Capturas: `capturas/2026-12-29-tarjeta-tras-resolver-antes.png` y `-despues.png`. No se probó en un iPhone físico ni con la
tarjeta que abre el correo.

## Límite

Un pendiente que perdió su fecha exacta antes de instalar este arreglo, o que bajó en otro teléfono, recupera el cierre de su
tarjeta y nada más: tocar «Guardar» en la tarjeta o abrir ese pendiente desde su aviso lo busca por la fecha exacta
(`LiveActivities24ApplePay.borrador`, `Avisos24AperturaBorrador.borrador`) y puede no encontrarlo; sigue en la Bandeja. Los
pendientes creados con el arreglo no pierden la fecha. Lo señaló el revisor; leído en el código, sin reproducir.
