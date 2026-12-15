---
id: 2026-12-14-mascota-construir-avisos-tutoriales
status: done
priority: medium
area: design-system
created: 2026-12-15
updated: 2026-12-15
source: Pieza 4 de 11 de la construcción de la mascota (ticket 2026-12-14-mascota-yala-construir, card YAL-439). Card YAL-450 (https://linear.app/yala-pe/issue/YAL-450/mascota-yala-ia-en-los-avisos-y-tutoriales-permiso-de-avisos-y).
---
# Mascota Yala IA en los avisos y tutoriales: permiso de avisos y cabecera de tutoriales

Card: [YAL-450](https://linear.app/yala-pe/issue/YAL-450/mascota-yala-ia-en-los-avisos-y-tutoriales-permiso-de-avisos-y).
Pieza 4 de 11 de [YAL-439](https://linear.app/yala-pe/issue/YAL-439). Puntos 3, 4 y 26 de las maquetas (tercera vuelta).

## Qué se hizo

- **Punto 3 · La hoja antes del permiso de avisos.** «¿Te aviso cuando importe?» con la Gota pidiendo permiso, el texto
  decidido y dos botones lado a lado a todo el ancho: «Ahora no» y «Activar avisos». Solo «Activar avisos» saca el
  diálogo de iOS. Sale en todo «Sí, recuérdame / avísame» con iOS sin preguntar: los pasos de cuenta y de presupuesto
  de Primeros pasos, los asistentes de cuenta y de presupuesto y el chat guiado. Con «Ahora no» no vuelve en la sesión
  (tampoco la hoja del paso de pagos). Con la mascota apagada, la hoja lleva una campana en vez de la Gota.
- **Punto 4 · La cabecera de Yala IA en los tutoriales.** La Gota, «Yala IA» y una línea de qué hace y qué no hace
  Yala, una sola vez, arriba del primer paso: guías de Integraciones (avisos del banco, Apple Pay, correo, tu IA, Siri y
  Atajos), las guías por pasos (Apple Pay, Face ID, reenvío del correo), los tutoriales de Más › Tutoriales y los mini
  tutoriales de Yala en tu pantalla de inicio (paso 7). Los pasos no cambian. Se apaga con Ajustes › Personalización ›
  Yala IA. Sin vidrio (va dentro del scroll), y VoiceOver lee la burbuja como texto.
- **Punto 26 · Fuera.** La cara de Yala IA como remitente de los avisos exige notificaciones de comunicación (capacidad
  nueva, `Info.plist` y `project.pbxproj`). Ticket `2026-12-15-mascota-avisos-remitente-yala-ia`, card YAL-461.
- Textos en la tabla `MascotaAvisos` de los 16 idiomas; pruebas en `YalaTests/MascotaAvisos/`.

## Capturas

En `~/Claude/entregas/2026-12-15-mascota-construir-avisos-tutoriales/evidencia/` (antes = Yala IA apagada, que pinta
cada tutorial como 2.4; después = encendida), y en el artifact del cierre.

## Decidido sin consultar

- **Las líneas de cada tutorial** (es-419; las 16 traducciones siguen el mismo sentido): bandeja «Te enseño a revisar lo
  que llega a la Bandeja. Nada se guarda sin que lo apruebes.», Apple Pay «Cuando pagas con Apple Pay, te dejo el monto
  y el comercio en la Bandeja. No muevo dinero ni pago nada por ti.», avisos del iPhone «Leo los avisos de pago que tu
  iPhone me pasa y te dejo cada gasto en la Bandeja. El texto no sale de tu iPhone.», tu IA «Tu asistente puede leer tus
  cuentas y registros, y dejar en la Bandeja lo que le pidas anotar. No puede borrar ni cambiar nada.», Siri y Atajos
  «Le dices a Siri cuánto y en qué, y yo lo anoto. Solo anoto lo que tú le dictas.», Face ID «Te enseño a pedir Face ID
  al abrir Yala. Es el bloqueo de tu iPhone: yo no veo ni guardo tu cara.», y las de registrar, cuentas, grupos,
  presupuestos, pagos, inicio, gráficas, panel, categorías, favoritos y compartir en `MascotaAvisos.strings`. La de
  bancos es la de Jürgen, literal.
- **La cabecera va solo en el primer paso** de cada guía (no en todos): «una sola vez por pantalla» y los pasos no se
  mueven a partir del segundo.
- **La Gota de la cabecera mide 40 pt**, entre el chico (28) y el mediano (56): a 28 no se leía la cara al lado de dos
  líneas de texto. Con texto grande se esconde si no cabe (regla del componente).
- **Con Yala IA apagada la hoja sigue saliendo, con una campana** en lugar de la Gota: es la explicación del permiso, no
  la voz de la mascota. La cabecera sí desaparece.
- **«Ahora no» dura la sesión de la app** (en memoria) y además gasta el aviso único de las otras hojas previas
  (`hasSeenNotificationPrimer`), para que ninguna repita la pregunta.
- **El paso de pagos de Primeros pasos conserva su hoja** «¿Te avisamos antes de cada pago?»: además de pedir el
  permiso enciende los avisos ya creados y las alertas de presupuesto, y cambiarla perdía eso. Solo deja de salir si ya
  se dijo «Ahora no» en la sesión. El Paso 0 decía lo contrario y se corrigió al construir.
- **Con texto de accesibilidad la hoja abre grande y los botones se apilan**: lado a lado se cortaban («Ahor…»). A
  tamaño normal, lado a lado y a todo el ancho, como se pidió.
- **Fuera de alcance, sin tocar**: la alerta propia de la guía de correos («Avisarme / Ahora no», la prueba
  `AvisoBancoPushUITests`) y las demás hojas previas de permiso (registros, alerta de presupuesto, pagos fuera de
  Primeros pasos). Unificarlas con la hoja de Yala IA es decisión de producto.

## Saltado o asumido

- **Punto 26** (remitente con la cara de Yala IA): ticket y card YAL-461.
- **El «antes» de los tutoriales** se capturó con Yala IA apagada (`-mascotaVisible NO`) sobre la misma build: la
  cabecera es lo único que cambia en esas pantallas. El «antes» de la hoja no tiene imagen: era el diálogo de iOS
  directo, que no se acepta en estas capturas.
- **Atajos**: su guía es la misma pantalla que la de Correo y Apple Pay, y su línea la fija la prueba; la captura
  automática se quedó en la página de Siri y Atajos sin abrir los pasos, y el tope de 30 min de pruebas de interfaz no
  dio para repetirla. El paso 7 con texto grande tampoco salió por lo mismo.
- **iPhone 14**: no se usó. Todo lo pedido se verificó en el simulador, sin aceptar el diálogo del sistema.

## Encontrado

- **Prueba roja preexistente de la guía de avisos de apps.** `IntegracionesGuia24UITests.test_avisos_hastaElPasoQueEscucha_conUnAvisoDeEjemplo`
  espera el detalle «sin conectar» tras un aviso que deja Yape conectada. También cae con la vista de `origin/2.4`.
  Ticket `2026-12-15-prueba-guia-avisos-apps-espera-detalle-sin-conectar`, card YAL-462.
