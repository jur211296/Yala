---
id: 2026-12-14-mascota-yala-construir
status: backlog
priority: medium
area: design-system
created: 2026-12-14
updated: 2026-12-15
source: Maquetas del 14-dic-2026, tres vueltas. Tercera, card YAL-443 (https://linear.app/yala-pe/issue/YAL-443/mascota-maquetas-finales-con-pantallas-fieles-a-la-app-tercera-vuelta). Primera, card YAL-438 (https://linear.app/yala-pe/issue/YAL-438/mascota-donde-va-como-se-mueve-su-forma-y-su-nombre-maquetas). Segunda, card YAL-441 (https://linear.app/yala-pe/issue/YAL-441/mascota-mas-lugares-con-ia-pro-y-grupos-y-gota-o-moneda-maquetas). Card de construcción YAL-439 (https://linear.app/yala-pe/issue/YAL-439).
---
# Yala IA: construir la mascota

Card: [YAL-439](https://linear.app/yala-pe/issue/YAL-439). Viene de [YAL-438](https://linear.app/yala-pe/issue/YAL-438/mascota-donde-va-como-se-mueve-su-forma-y-su-nombre-maquetas),
de [YAL-441](https://linear.app/yala-pe/issue/YAL-441/mascota-mas-lugares-con-ia-pro-y-grupos-y-gota-o-moneda-maquetas)
y de [YAL-443](https://linear.app/yala-pe/issue/YAL-443/mascota-maquetas-finales-con-pantallas-fieles-a-la-app-tercera-vuelta).

Todo está decidido: la construcción va en 11 piezas (tabla al final). La referencia visual es la tercera vuelta,
https://claude.ai/artifact/7Ebaw92WUB72NWhW5QMWcg (fuente: `docs/propuestas/2026-12-14-mascota-yala-fiel/`), **como guía
de intención y no al píxel**: las maquetas tenían textos superpuestos. Se construye con el estilo real de Yala (DS,
tipografía, colores, espaciados, chips y botones reales) y se verifica con capturas reales de Yala Dev en el simulador. Si
se vuelven a usar maquetas, se rehacen sin textos superpuestos. La segunda vuelta
(https://claude.ai/artifact/WaX3NizqgHxriw1PBkF2CL) y la primera (https://claude.ai/artifact/3MLc72AsxtckvH5BeMyrAq)
quedan como historia; la primera sigue valiendo para estados y accesibilidad.

## Base que no se reabre (14-nov-2026)

Personalizable, en SwiftUI nativo con prototipo medido y Rive como plan B. El roadmap la pone en la 2.5 junto a las
rachas.

## Decisiones finales de Jürgen

**14-dic, 13:47 y 17:49 (cards de la primera y la segunda vuelta):**
- **Forma: la Gota** en toda la app. La Moneda se descarta.
- **Nombre: «Yala IA»**, sin un nombre aparte, y no se puede cambiar. Personalización: color y accesorio, no el nombre.
- **Bien presente en IA, Pro y Grupos**: todo lo de IA, todo lo Pro y Grupos lo comunica la mascota o aparece en ello.
- **IA (cara de Yala IA):** avatar del chat; aparece al escuchar, pensar, proponer, crear con el asistente, en el
  resultado y en el error. En el chat, solo pequeña a la izquierda de su burbuja: sin mascota grande abajo y sin
  apariciones extra en las tarjetas que propone.
- **Pro (presenta):** presenta la oferta y explica cada función Pro una vez. Nunca en la hoja de cobro de Apple, al
  cancelar ni con cuentas atrás.
- **Grupos (presente):** empezar, grupo creado e invitar, saldos y «Cuentas claras». Sin rojo y sin señalar.

**14-dic, 20:40 (tercera vuelta; mandan sobre todo lo anterior):**
- **Encabezado compacto de la Bandeja: B.** Título grande y «Guardar los N listos» en una barra fija abajo solo si hay
  listos.
- **6 · borradores de la IA en la Bandeja: sin mascota.** La mascota va **dentro del ícono (i) del título**, y en **todos
  los (i) de la app**.
- **9 · chat de Yala IA: A.** Píldoras chicas grises bajo el saludo.
- **21 · saldos del grupo: A.** La frase en el total de Compartido.
- **22, 3, 4, 10, 11 y 27: OK.** Todo lo demás también, con lo que ya se había decidido.

## Lugares (28)

1 bienvenida · 2 Primeros pasos · 3 permiso de avisos (hoja de Yala antes del diálogo de iOS, los dos botones uno al lado
del otro y a todo lo ancho) · 4 avisos de banco (la misma cabecera, Yala IA y una línea, en todos los tutoriales: banco,
Apple Pay, Atajos, Face ID) · 5 voz · 6 Bandeja: la mascota en el (i) del título, no en los borradores · 7 primer registro
· 8 Bandeja al día · 9 chat (avatar junto a su burbuja y píldoras chicas grises) · 10 Yala IA propone registros (solo el
avatar del 9 junto a su mensaje) · 11 crear con el asistente (el banner «Presupuestos para ti» a todo lo ancho) · 12 Yala IA
pensando y si falla · 13 estadísticas con IA · 14 hitos · 15 vacíos · 16 presupuestos cerca y pasados · 17 oferta Pro · 18
función Pro · 19 Grupos: empezar · 20 grupo creado · 21 saldos en el total de Compartido · 22 cuentas claras · 23 carga
(solo pasados 10 s) · 24 errores · 25 Ajustes › Yala IA · 26 avisos push (la cara como remitente solo en los avisos de la
IA) · 27 Live Activity (logo de Yala + mascota, en las de voz, Bandeja y registros) · todos los (i) de la app.

Para después: **28 · widget**, con las rachas de 2.5.

## Qué tiene que cumplir

- Se apaga entera en Ajustes › Personalización › Yala IA y por sitio (vacíos, errores y carga; presupuestos e hitos;
  Grupos). Lo que es la IA misma (chat, voz, borradores, chispa) no se apaga por sitio.
- Nunca encima de un importe, del teclado o de «Guardar». Con «Ocultar montos», sin cifras.
- Reducir movimiento: cambia de cara sin animar. VoiceOver: la mascota es decoración; la burbuja y la chispa («Lo
  preparó Yala IA») se leen como texto.
- Texto grande: la burbuja crece y baja a su línea; la mascota no pasa de 64 pt en pantallas de uso y, si no cabe, se
  esconde.
- Nada depende solo del color; el presupuesto pasado y los saldos de Grupos no usan rojo.
- Sin vidrio dentro de listas que se desplazan (`.claude/rules/swiftui-ds.md`).
- Rendimiento: prototipo medido en el iPhone 14 (pieza 1).

## El componente (pieza 1)

Vive en `Yala/App/DesignSystem/Mascota/` y su API está documentada en los comentarios de `MascotaGota.swift`. Lo que
usan las demás piezas: `MascotaGota(estado:lado:paleta:animada:)`, `MascotaPaleta(tema: theme)`,
`appPreferences.muestraMascota(en: MascotaSitio)`, `.mascotaContexto(.bienvenida)`, `.mascotaSinAnimar()`,
`InfoAyudaEtiqueta()` para los (i) y `ChispaYalaIA()`. El detalle, la medida y lo decidido sin consultar están en
`tickets/done/2026-12-14-mascota-construir-componente-base.md`.

## Pendiente, fuera de las piezas

- **Revisión legal de «Yala IA»** como nombre de la función: hay una marca «YALA» de un tercero en la clase 36 de
  INDECOPI. Sigue abierta; ninguna pieza la resuelve ni cambia el nombre.

## Las 11 piezas

| # | Pieza (slug) | Card | Estado |
|---|---|---|---|
| 1 | `mascota-construir-componente-base` — la Gota como componente y el (i) con mascota | [YAL-447](https://linear.app/yala-pe/issue/YAL-447) | Hecha (PR de la pieza 1) |
| 2 | `mascota-construir-chat` — avatar junto a su burbuja y sugerencias sobrias | [YAL-448](https://linear.app/yala-pe/issue/YAL-448) | Lista para lanzar |
| 3 | `mascota-construir-grupos` — empezar, invitar, saldos en el total de Compartido y cuentas claras | [YAL-449](https://linear.app/yala-pe/issue/YAL-449) | Lista para lanzar |
| 4 | `mascota-construir-avisos-tutoriales` — permiso de avisos y cabecera de tutoriales | [YAL-450](https://linear.app/yala-pe/issue/YAL-450) | Lista para lanzar |
| 5 | `mascota-construir-bienvenida-primeros-pasos` — bienvenida, Primeros pasos y el primer registro | [YAL-451](https://linear.app/yala-pe/issue/YAL-451) | Lista para lanzar |
| 6 | `mascota-construir-vacios-errores-ajustes` — vacíos, carga lenta, errores y Ajustes › Yala IA | [YAL-452](https://linear.app/yala-pe/issue/YAL-452) | Lista para lanzar |
| 7 | `mascota-construir-presupuestos-estadisticas-pro` — presupuestos, estadísticas, hitos y Yala Pro | [YAL-453](https://linear.app/yala-pe/issue/YAL-453) | Lista para lanzar |
| 8 | `mascota-construir-live-activity-logo` — junto al logo en las Live Activities | [YAL-454](https://linear.app/yala-pe/issue/YAL-454) | Lista para lanzar |
| 9 | `mascota-construir-iconos-info-panel-planificacion` — (i) en Panel, Planificación, Reportes y formularios | [YAL-455](https://linear.app/yala-pe/issue/YAL-455) | Lista para lanzar |
| 10 | `mascota-construir-iconos-info-ajustes-resto` — (i) en Ajustes, bienvenida, Grupos y el resto | [YAL-456](https://linear.app/yala-pe/issue/YAL-456) | Lista para lanzar |
| 11 | `mascota-construir-bandeja` — encabezado compacto y el (i) del título | [YAL-457](https://linear.app/yala-pe/issue/YAL-457) | Backlog |

Cada pieza escribe su propio ticket y no toca este.
