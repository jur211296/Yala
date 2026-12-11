---
id: 2026-12-07-maquetas-live-activities-2-4
status: done
priority: medium
area: notifications
created: 2026-12-07
updated: 2026-12-09
source: Pedido de Jürgen (7-dic-2026, sesión 2 de 8 de maquetas 2.4). Diseño en docs/propuestas/live-activities-2-4/. Lotes L11 y L15 del roadmap 2.4. Card tablero-live-activities-2-4-construir-las-cuatro-r66k
---
# Live Activities de Yala: Apple Pay, pago planificado, presupuesto y voz (2.4)

**Construido el 9-dic-2026** con la propuesta **A1 «Recibo»** que eligió Jürgen (artifact
https://claude.ai/artifact/MPZPs5FkSaQGS91aRSM8Qn, fuente `docs/propuestas/live-activities-2-4/index.html`) y **una
excepción suya: el pago planificado no tiene «Posponer»** (ni botón, ni texto, ni intent); lleva «Editar», que abre el
editor de ese pago. Lo fija `LiveActivities24SinPosponerTests`.

Lo que queda es device-QA en el iPhone 14: el guion está abajo. Capturas en `capturas/2026-12-08-live-activities-2-4/`.

## Qué cambia para la persona

- **Apple Pay.** Tras pagar, la pantalla bloqueada muestra «Registramos tu gasto» con el monto a la derecha, «comercio ·
  tarjeta» y, en etiquetas, la cuenta y la categoría que Yala sugiere. «Editar» abre la Bandeja con ese gasto y
  «Guardar» lo guarda sin abrir Yala. Sin cuenta: un solo «Completar». Sin monto: «Completar en Yala». Tras guardar:
  «Guardado ✓» y «Deshacer», que devuelve el gasto a la Bandeja.
- **Pago planificado.** Nombre, monto, «Vence hoy» y la cuenta. «Marcar pagado» → «Pagado ✓» y «Deshacer». «Editar»
  abre el editor del pago. Sin cuenta: un solo «Elegir cuenta», que abre el mismo editor.
- **Presupuesto.** Nombre, % grande, «S/ X de S/ Y» y una barra que se llena al aparecer (sin animación con Reducir
  movimiento). Verde; naranja desde el 90 %; rosa al pasarse. Sin botones: tocarla abre el presupuesto. Una tarjeta por
  umbral (el más alto cruzado), con el mismo cálculo que el aviso.
- **Voz.** «Escuchando…», el reloj y las últimas palabras, con «Cancelar» y «Listo». Salir de Yala pausa la grabación:
  «En pausa» y «Seguir». Al terminar: «En tu Bandeja» con lo entendido. Sin Pro no hay tarjeta. Sin audio en segundo plano.
- **Duración.** 5 min sin tocarla → se va y sale la notificación de hoy (con su limpieza y el silencio de 22:00 a 7:00).
  Si se usó, el resultado se va a los 2 min y no sale aviso de respaldo.
- **Isla.** Compacta: icono + monto, el % en su color o el reloj; «✓» tras la acción. Expandida: la tarjeta con sus botones.
- **Live Activities apagadas en Ajustes de iOS:** todo funciona como hoy.

## Paso 0: lo medido y lo que no

- **Medido en el simulador:** las cuatro tarjetas en la pantalla bloqueada, en claro, oscuro y AX5 (capturas). Medido
  también que iOS recorta lo que pasa de ~160 pt de alto: la primera versión del recibo perdía la cabecera y medio botón,
  y por eso icono, título y cifra van en una fila.
- **NO medido: si el intent de Apple Pay abre la tarjeta con Yala cerrada.** El simulador no corre automatizaciones de
  Wallet y el iPhone 14 estaba ocupado por otra sesión (Device MCP). Sin pagos reales, se prueba con el guion de abajo.
- **NO medido:** «Guardar» con el teléfono bloqueado (protección de datos del almacén) y si iOS pide Face ID antes de
  correr el botón. Si el almacén no se abre bloqueado, «Guardar» se apunta en el App Group y se cumple al volver a Yala.
- **NO medido:** la isla. La captura del simulador (`simctl io`) no pinta la isla; se mira en el teléfono.

## Guion de prueba en el iPhone 14 (Yala Dev, cuenta de staging)

Datos de prueba: todo con nombre `PRUEBA-…`; se borra al terminar.

1. Ajustes de iOS → Yala Dev → Live Activities: encendidas.
2. **Apple Pay sin pagar de verdad.** En Atajos crea un atajo nuevo con la acción «Registrar pago de Apple Pay» de
   Yala Dev, monto `S/ 12.50` y comercio `PRUEBA-Tambo`. Cierra Yala Dev desde el selector de apps y ejecuta el atajo.
   - Esperado: en la pantalla bloqueada sale «Registramos tu gasto · S/ 12.50». Si sale solo la notificación de
     siempre, el intent no abre la tarjeta con Yala cerrada: apúntalo (es el dato del Paso 0).
3. Bloquea el teléfono y toca «Guardar». Anota si pide Face ID. Abre Yala: el gasto no está en la Bandeja y sí en
   Registros.
4. Repite el 2 y, tras «Guardar», toca «Deshacer». Abre Yala: el gasto vuelve a la Bandeja como pendiente.
5. Repite el 2 sin tocar nada durante 5 min: la tarjeta se va y llega la notificación de siempre.
6. **Pago planificado.** Crea `PRUEBA-Netflix`, gasto con categoría y cuenta, que venza hoy. Abre Yala: sale la tarjeta.
   Toca «Editar» con Yala abierta y otra vez con Yala cerrada: abre el editor de ese pago. «Marcar pagado» → «Pagado ✓».
7. **Presupuesto.** Crea `PRUEBA-Comida` de S/ 100 y registra S/ 92: sale la tarjeta naranja al 92 %. Tócala: abre el
   presupuesto.
8. **Voz** (con Pro): empieza a dictar y sal de Yala. La isla dice «En pausa». «Seguir» vuelve a Yala y retoma.
9. Mira la isla compacta y la expandida (mantén pulsada la isla) en los casos 2, 6 y 8.
10. Borra `PRUEBA-Tambo`, `PRUEBA-Netflix`, `PRUEBA-Comida` y el atajo de prueba.

## Decidido sin consultar

- **Una sola URL** `<esquema>://live?d=<destino>[&editar=1][&r=<respaldo>]`, con el destino de la notificación de hoy.
  El esquema es el del build (`yaladev` en Yala Dev): con `yala` fijo, los botones no abrían nada en Yala Dev.
- **Apple Pay abre la tarjeta desde el intent** (`ApplePayTransactionIntent` adopta `LiveActivityIntent`). Hay que
  medirlo en el teléfono (Paso 0).
- **Pago y presupuesto solo abren tarjeta con Yala delante.** iOS solo deja abrir una Live Activity desde la app en
  primer plano (o por push del servidor, fuera de alcance). Con Yala cerrada sale la notificación de siempre.
- **«Editar» del pago, con Yala abierta o cerrada, va por el mismo camino**: el enlace pasa por `AppBootstrapper`, que
  lo difiere hasta que el arranque termina; el detalle se empuja y el editor se abre encima a los 450 ms (una hoja
  pedida a mitad del empuje la descarta UIKit). Con Yala cerrada lo fija el XCUITest; con Yala abierta, el guion (6).
- **No abren tarjeta:** pagos de grupo, ingresos, de monto variable o sin categoría, y un pago unido a otro en la Bandeja.
- **Naranja desde el 90 %** en la tarjeta (en Presupuestos de la app es el 80 %): es lo que eligió Jürgen.
- **La tarjeta es oscura también en modo claro** (fondo de tarjeta de los widgets); el texto se lee igual.
- **Sin la cabecera «Yala · Apple Pay» pintada:** iOS recorta la tarjeta a ~160 pt. La dice VoiceOver.
- **Resumen de la voz:** «monto · nota» y «(+N)» si entendió más de un registro.
- **Términos de la Bandeja** por idioma, los de `inbox.title` de cada uno.

## Pruebas

- Unit: `YalaTests/LiveActivities24/` (19 casos): tablas de botones, tramos y progreso, enlaces, caducidad del
  «Editar», estados de la voz y el test de «sin Posponer».
- XCUITest: `YalaUITests/LiveActivities24/` (4): voz en pausa al volver y «Seguir»; «Guardar» saca el gasto de la
  Bandeja (control) y «Deshacer» lo devuelve; «Editar» abre el editor del pago.

## Fuera

- Elegir cuenta o categoría con botones en la tarjeta (propuesta B) y la propuesta C.
- Grabar con Yala en segundo plano.
- Abrir tarjetas por push del servidor (pago y presupuesto con Yala cerrada): para Dan.
