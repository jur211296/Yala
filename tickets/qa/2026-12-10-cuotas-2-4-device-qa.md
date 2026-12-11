---
id: 2026-12-10-cuotas-2-4-device-qa
status: qa
qa-status: needs-device-testing
priority: medium
area: planning
created: 2026-12-10
updated: 2026-12-10
source: Lote P04 de Cuotas 2.4 (encargo 2026-12-10-cuotas-2-4-construir). Card `tablero-pagos-en-cuotas-registrar-una-compra-a-p-7jy1`. Ticket padre tickets/backlog/2026-12-07-maquetas-cuotas-y-ahorros-2-4.md
---

# Cuotas 2.4 en el iPhone: una compra en cuotas y su aviso de tarjeta

En el simulador está todo probado: unitarias, XCUITest y capturas en claro, oscuro y AX5
(`capturas/2026-12-10-cuotas-2-4/`). Quedan dos cosas que el simulador no enseña bien: cómo se ve y se toca en un
teléfono de verdad, y el aviso de la tarjeta, que es una notificación local con fecha.

No bloquea el merge. Va en el iPhone 14 de pruebas con **Yala Dev** (staging), no con TestFlight: así no se toca la
cuenta real.

## Montaje

1. Instala Yala Dev de la rama `2.4` (la que lleve el PR de Cuotas) en el iPhone 14.
2. Entra con `test@yala-app.pe`.
3. Ten una tarjeta de crédito de prueba con su día de pago puesto. Si no la hay, créala y llámala `PRUEBA-Visa`.

## Pasos

1. **Registro → gasto → «Pasar a cuotas».** Registra un gasto de S/ 1,200 con `PRUEBA-Visa` y nómbralo
   `PRUEBA-Televisor`. Ábrelo y sube la hoja entera, porque a media altura «Pasar a cuotas» queda bajo los botones de
   abajo. Toca «Pasar a cuotas» y elige 6 cuotas sin intereses.
   - Esperado: en «Así queda», la cuota es S/ 200.00 y «Pagas en total» S/ 1,200.00. Al guardar, el detalle enseña la fila «Cuotas» en vez del botón.
2. **Planificación → chip «Cuotas».** Comprueba que los chips son Presupuestos · Planificados · Cuotas.
   - Esperado: `PRUEBA-Televisor` aparece bajo `PRUEBA-Visa` con «Cuota 1 de 6» y lo que falta.
3. **Ficha de la tarjeta → estado de cuenta.**
   - Esperado: «Facturado» no cuenta los S/ 1,000 que faltan. Solo cuenta la cuota del mes.
4. **Aviso de la tarjeta.** Ajustes → Notificaciones: el aviso de `PRUEBA-Visa` encendido.
   - Esperado: el texto del aviso dice «Incluye: PRUEBA-Televisor (1 de 6).» Se ve en la notificación programada; si
     no hay forma de verla antes de la fecha, basta con que llegue ese día.
5. **Planificados → «Agregar préstamo».** Crea `PRUEBA-Préstamo` de S/ 10,000 al 18.5 % en 24 cuotas.
   - Esperado: la cuota es S/ 494.88 y el interés total S/ 1,877.09. Sale arriba de la lista con su avance.
6. **Borrar.** Borra `PRUEBA-Televisor`, `PRUEBA-Préstamo` y, si la creaste, `PRUEBA-Visa`.
   - Esperado: no queda nada `PRUEBA-…` en Registros, Planificados ni Cuotas.

## Qué no se prueba aquí

- Dos teléfonos y una versión vieja de la app: lo cubren `CuotasNubeSyncTests` (Modo Nube) y
  `PersonalCloudKitSchemaParityTests` (iCloud). En un teléfono real necesita que Dan despliegue antes el servidor y el
  esquema de producción.
