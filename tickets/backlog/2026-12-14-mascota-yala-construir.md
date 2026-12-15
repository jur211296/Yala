---
id: 2026-12-14-mascota-yala-construir
status: backlog
priority: medium
area: design-system
created: 2026-12-14
updated: 2026-12-14
source: Maquetas del 14-dic-2026, tres vueltas. Tercera, card YAL-443 (https://linear.app/yala-pe/issue/YAL-443/mascota-maquetas-finales-con-pantallas-fieles-a-la-app-tercera-vuelta). Primera, card YAL-438 (https://linear.app/yala-pe/issue/YAL-438/mascota-donde-va-como-se-mueve-su-forma-y-su-nombre-maquetas). Segunda, card YAL-441 (https://linear.app/yala-pe/issue/YAL-441/mascota-mas-lugares-con-ia-pro-y-grupos-y-gota-o-moneda-maquetas). Card de construcción YAL-439 (https://linear.app/yala-pe/issue/YAL-439).
---
# Yala IA: construir la mascota que elijas en las maquetas

Card: [YAL-439](https://linear.app/yala-pe/issue/YAL-439). Viene de [YAL-438](https://linear.app/yala-pe/issue/YAL-438/mascota-donde-va-como-se-mueve-su-forma-y-su-nombre-maquetas)
de [YAL-441](https://linear.app/yala-pe/issue/YAL-441/mascota-mas-lugares-con-ia-pro-y-grupos-y-gota-o-moneda-maquetas)
y de [YAL-443](https://linear.app/yala-pe/issue/YAL-443/mascota-maquetas-finales-con-pantallas-fieles-a-la-app-tercera-vuelta).

**Espera a Jürgen solo en cuatro puntos: 6, 9, 21 y 22.** Los elige en el artifact de la tercera vuelta,
https://claude.ai/artifact/7Ebaw92WUB72NWhW5QMWcg (fuente: `docs/propuestas/2026-12-14-mascota-yala-fiel/`), junto con
el encabezado compacto de la Bandeja. Cada maqueta de ahí parte de la captura real de Yala Dev y es la referencia
visual para construir. Lo que guarde ahí manda sobre este ticket. La segunda vuelta
(https://claude.ai/artifact/WaX3NizqgHxriw1PBkF2CL) y la primera (https://claude.ai/artifact/3MLc72AsxtckvH5BeMyrAq)
quedan como historia; la primera sigue valiendo para estados, accesibilidad y personalización de color y accesorio.

## Base que no se reabre (14-nov-2026)

Se hace después de la 2.3, personalizable, en SwiftUI nativo con prototipo medido y Rive como plan B. El roadmap la
pone en la 2.5 junto a las rachas.

## Lo que decidió Jürgen el 14-dic-2026 (13:47, en la card de las primeras maquetas)

- **Dos formas vivas:** la Gota y la Moneda siguen abiertas (cerrado a las 17:49: gana la Gota, ver abajo).
- **Bien presente en IA, PRO y Grupos:** todo lo de IA, todo lo PRO y Grupos lo comunica la mascota o aparece en ello, no
  apenas un poco. Esto reemplaza el comportamiento «discreta» que recomendaba la primera vuelta para esos tres frentes.
- **Más lugares que los siete del 14-nov.**
- **Nombre: «Yala IA»**, sin un nombre aparte. Los diez nombres de la primera vuelta (Yali incluido) quedan descartados.

## Lo que decidió Jürgen el 14-dic-2026 (17:49, en la card de la segunda vuelta)

- **Forma (parte 5, A):** la Gota en toda la app. La Moneda se descarta.
- **Nombre (parte 6, A):** «Yala IA», y no se puede cambiar. Personalización: color y accesorio, no el nombre.
- **IA (parte 2, B, «Cara de Yala IA»):** la mascota es el avatar del chat y aparece al escuchar, pensar, proponer, crear
  con el asistente, en el resultado y en el error. En el chat, solo pequeña a la izquierda de su burbuja (punto 9): sin
  mascota grande abajo y sin «apariciones extra» en las tarjetas que propone (punto 10).
- **PRO (parte 3, B, «Presenta»):** presenta la oferta y explica cada función Pro una vez. Nunca en la hoja de cobro de
  Apple, al cancelar ni con cuentas atrás.
- **Grupos (parte 4, B, «Presente»):** empezar, grupo creado e invitar, saldos y «Cuentas claras». Sin rojo y sin señalar.

## Lugares (28), con su estado al cerrar la tercera vuelta

Aceptados tal cual: 1 bienvenida · 2 Primeros pasos · 5 voz · 7 primer registro · 8 Bandeja al día · 12 Yala IA pensando
y si falla · 13 estadísticas con IA · 14 hitos · 15 vacíos · 16 presupuestos cerca y pasados · 17 oferta Pro · 18 función
Pro · 19 Grupos: empezar · 20 grupo creado · 23 carga (solo pasados 10 s) · 24 errores · 25 Ajustes › Yala IA · 26 avisos
push (la cara como remitente solo en los avisos de la IA).

Aceptados con ajuste:
- **3 · permiso de avisos:** hoja de Yala antes del diálogo de iOS, con los dos botones uno al lado del otro y a todo lo ancho.
- **4 · avisos de banco:** la misma cabecera (Yala IA y una línea) en todos los tutoriales: banco, Apple Pay, Atajos, Face ID.
- **10 · Yala IA propone registros:** solo el avatar del 9 junto a su mensaje.
- **11 · crear con el asistente:** el banner «Presupuestos para ti» a todo lo ancho, como las tarjetas de presupuesto.
- **27 · Live Activity:** logo de Yala + mascota, en las de voz, Bandeja y registros.

Para después: **28 · widget**, con las rachas de 2.5.

**Pendientes de confirmar (recomendada marcada en el artifact):**
- **6 · borradores de la IA en la Bandeja:** A, una línea de Yala IA bajo el título en el sitio del texto explicativo
  (recomendada), o B, bajo las pestañas con un texto según la pestaña. En las dos: sin «Toca ✓ para elegir varios» y con
  «Seleccionar» en Primary arriba.
- **Encabezado compacto de la Bandeja** (pedido del 14-dic 18:12, va con el 6): B, título grande y «Guardar los N listos»
  en una barra fija abajo solo si hay listos (recomendada; el primer registro sube de 479 a 294 pt), A o C.
- **9 · chat:** A, píldoras chicas grises bajo el saludo (recomendada), B lista sobria con icono, o C sugerencias sobre el campo.
- **21 · saldos:** B, Yala IA en el título «Para quedar a mano» con una frase y «¿Cómo se calcula?» (recomendada), A en el
  total de Compartido, o C nota dentro de la lista.
- **22 · cuentas claras:** si gana B en el 21, ocupa ese mismo sitio cuando nadie debe nada.

## Qué tiene que cumplir

- Se apaga entera en Ajustes › Personalización › Yala IA y por sitio (vacíos, errores y carga; presupuestos e hitos;
  Grupos). Lo que es la IA misma (chat, voz, borradores, chispa) no se apaga por sitio.
- Nunca encima de un importe, del teclado o de «Guardar». Con «Ocultar montos», sin cifras.
- Reducir movimiento: cambia de cara sin animar. VoiceOver: la mascota es decoración; la burbuja y la chispa («Lo
  preparó Yala IA») se leen como texto.
- Texto grande: la burbuja crece y baja a su línea; la mascota no pasa de 64 pt en pantallas de uso y, si no cabe, se
  esconde.
- Nada depende solo del color; el presupuesto pasado y los saldos de Grupos no usan rojo.
- Rendimiento: prototipo medido en el iPhone 14 antes de llenar los lugares. Sin vidrio dentro de listas que se
  desplazan (regla de `.claude/rules/swiftui-ds.md`).

## Antes de construir

1. Jürgen confirma 6, 9, 21, 22 y el encabezado de la Bandeja en el artifact de la tercera vuelta.
2. Revisión legal de «Yala IA» como nombre de la función (hay una marca «YALA» de un tercero en la clase 36 de INDECOPI).
3. `/spec` sobre este ticket con lo elegido.
