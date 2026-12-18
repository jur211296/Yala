# Live Activity del correo del banco · Parte 2: la app

Card YAL-561. La Parte 1 (servidor, YAL-560) abre la tarjeta con un push y, a los 5 minutos, la cambia por el aviso:
`servidor.md`, en esta misma carpeta. Esta parte es lo que hace el iPhone.

## Qué ve la persona

1. **Llega un gasto del correo del banco** y, con Live Activities permitidas, aparece en la pantalla bloqueada y en la isla
   la tarjeta de Apple Pay: «Registramos tu gasto», el monto, el comercio, la cuenta y la categoría.
2. **«Guardar»** lo aprueba sin abrir Yala. La tarjeta enseña «Guardado» con el resumen 2 minutos y se va. Si Yala
   estaba cerrada y el borrador aún no estaba en el teléfono, el pedido espera y se cumple al abrir Yala; la tarjeta solo
   dice «Guardado» si enseñaba cuenta y categoría.
3. **Si le falta algo** (cuenta, categoría, su formulario, parece repetido) no se guarda solo: la tarjeta pasa a
   «Aprobar en Yala», que abre el gasto en la Bandeja.
4. **«Editar» o tocar la tarjeta** abre el gasto en la Bandeja y la tarjeta se va (el servidor ya no manda el aviso).
5. **Si no la toca**, a los 5 minutos llega el aviso de siempre. **Mantenido pulsado** enseña la ficha del pago
   automático: chips de cuenta y categoría con la sugerida elegida, «Aprobar» (pide Face ID con el teléfono bloqueado) y
   «Cambiar en Yala». No ofrece «Recordar en 1 hora».
6. **Sin ficha posible** (es un ingreso, la cuenta sugerida no es una de las suyas, o Yala no ha apuntado sus cuentas)
   el aviso se ve como hoy.

## Qué se construyó

| Pieza | Dónde |
|---|---|
| Atributos que manda el servidor (`TarjetaBancoCorreoAtributos`) y la acción `guardarCorreo` | `LiveActivities24Atributos.swift` |
| La tarjeta (la cara de Apple Pay tal cual) y su registro | `YalaWidgets/LiveActivities24/LiveActivities24Tarjetas.swift`, `YalaWidgetsBundle.swift` |
| Permiso de inicio, token de cada tarjeta, Guardar, pedidos con Yala cerrada | `LiveActivities24Correo.swift` |
| Los once textos de la plantilla, en el idioma de Yala | `LiveActivities24CorreoTextos.swift` + `LiveActivities24.strings` (16 idiomas) |
| La ficha del aviso, armada en la extensión | `Avisos24/FichaCorreoBanco.swift` + `YalaNotificacionSinDuplicar/NotificationService.swift` |
| Categoría `yala.avisos24.correoBanco` | `Avisos24Envio.swift`, `YalaNotificacionAprobar/Info.plist` |
| Llamadas al servidor (`inicio-token`, `actividad-token`, `usada`) | `BankEmailClient.avisarTarjetaCorreo` |

Cuándo habla con el servidor: el permiso de inicio se registra al llegar el token, al cambiar el idioma y al volver a
primer plano si cambió el token, el idioma, la mascota o la moneda principal (y una vez por semana). Solo con sesión
iniciada, el correo del banco conectado y Live Activities permitidas. Nunca se registra monto, comercio ni token.

## Cómo probarlo en el simulador

1. Yala Dev en el simulador, con sesión y el correo del banco conectado, o el seam de pruebas.
2. Abrir la tarjeta con un push de inicio (el `apns` de `servidor.md`, sección «Push de inicio»):
   `xcrun simctl push <udid> com.jurgenschmidt.yala.dev inicio.apns`.
3. Pantalla bloqueada: `xcrun simctl ui <udid> appearance light|dark` y el botón de bloqueo.
4. El aviso: `xcrun simctl push <udid> com.jurgenschmidt.yala.dev aviso.apns` con `category yala.avisos24.correoBanco` y,
   mantenido pulsado, la ficha. Yala tiene que haber pasado a segundo plano una vez (apunta ahí sus cuentas).

Lo que el simulador no da: el push real de APNs con el token registrado (eso pide la Parte 1 desplegada) y el Face ID
del botón «Aprobar» con el teléfono bloqueado.

## Para encenderlo

1. Desplegar la Parte 1 (Dan): gateway, migración y bandera.
2. Subir una build con esta parte. Hasta entonces el servidor no tiene tokens a los que mandar, y todo sigue como hoy.
