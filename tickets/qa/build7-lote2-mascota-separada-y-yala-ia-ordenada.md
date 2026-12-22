---
id: build7-lote2-mascota-separada-y-yala-ia-ordenada
status: qa
priority: high
area: "mascota-yala-ia"
created: 2026-12-22
updated: 2026-12-22
card: YAL-678
source: "comentarios de Jürgen sobre la build 6 de 2.4 (21-dic-2026), build 7 lote 2"
---

# La mascota se separa del «+» y lo de Yala IA queda en orden

## Qué cambia para quien la usa

1. **La mascota ya no se sienta en el «+».** Flota encima, un poco más grande (56 pt, antes 48), de pie sobre su propio
   suelo y con aire hasta el botón. El «+» se toca entero, también por arriba y al mantenerlo pulsado. Al final de cada
   página hay sitio para ella: en Compartido ya no tapa el importe del último grupo.
2. **Yala IA sin fondo amarillo** en «Nuevo registro» y en el abanico: un círculo del color de las tarjetas con borde
   índigo, en claro y en oscuro. Con la mascota apagada sigue la chispa sobre dorado.
3. **La nota de salud tiene jerarquía:** la nota en grande y en negrita, el siguiente paso en gris debajo y lo que la
   nota no ve en pequeño.
4. **Compartido se entiende de un vistazo:** una línea por grupo, que lo nombra una vez, con quién le debe a quién y
   cuánto («En Piso, Beto te debe S/ 30.00, y tú le debes S/ 40.00 a Ana.»). Dos grupos como mucho y, si hay más,
   «También tienes cuentas pendientes en otros grupos.». Con «Ocultar montos», sin cifras.
5. **Personalización abre con «Yala IA»:** botón, mascota, tono y resumen, juntos y con nombres distintos.

## Decisión que cambia

La opción A del 14-dic decía lo que te deben sin importe y sin nombrar a una persona sola. Ahora los dos lados llevan
nombre e importe, tratados igual. Las tarjetas de debajo ya enseñaban esos mismos datos.

## Lo que sigue igual

Lo que flota tapa algo a mitad del scroll, como el «+»; lo garantizado es el final de la página. Ninguna preferencia
guardada cambia.

## QA de Jürgen (visto bueno, iPhone)

1. Abre Yala en el Panel. La mascota flota encima del «+», separada.
2. Toca el «+» por su borde de arriba: abre «Nuevo registro». Yala IA va sobre un círculo limpio. Cierra la hoja.
3. Mantén pulsado el «+»: sale el abanico y la mascota se aparta.
4. Toca la mascota: abre Yala IA.
5. Ve a Compartido, lee la frase bajo el total y baja hasta el final: el último importe se ve entero.
6. Ajustes › Personalización: la primera sección es «Yala IA», con sus cuatro filas.

Capturas de antes y después en `capturas/2026-12-21-build7-lote2/`.
