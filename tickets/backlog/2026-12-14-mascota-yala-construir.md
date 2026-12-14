---
id: 2026-12-14-mascota-yala-construir
status: backlog
priority: medium
area: design-system
created: 2026-12-14
updated: 2026-12-14
source: Maquetas del 14-dic-2026, dos vueltas. Primera, card YAL-438 (https://linear.app/yala-pe/issue/YAL-438/mascota-donde-va-como-se-mueve-su-forma-y-su-nombre-maquetas). Segunda, card YAL-441 (https://linear.app/yala-pe/issue/YAL-441/mascota-mas-lugares-con-ia-pro-y-grupos-y-gota-o-moneda-maquetas). Card de construcción YAL-439 (https://linear.app/yala-pe/issue/YAL-439).
---
# Yala IA: construir la mascota que elijas en las maquetas

Card: [YAL-439](https://linear.app/yala-pe/issue/YAL-439). Viene de [YAL-438](https://linear.app/yala-pe/issue/YAL-438/mascota-donde-va-como-se-mueve-su-forma-y-su-nombre-maquetas)
y de [YAL-441](https://linear.app/yala-pe/issue/YAL-441/mascota-mas-lugares-con-ia-pro-y-grupos-y-gota-o-moneda-maquetas).

**Espera a Jürgen.** Elige en el artifact de la segunda vuelta, https://claude.ai/artifact/WaX3NizqgHxriw1PBkF2CL (fuente:
`docs/propuestas/2026-12-14-mascota-yala-lugares/`). Lo que guarde ahí manda sobre este ticket. La primera vuelta
(https://claude.ai/artifact/3MLc72AsxtckvH5BeMyrAq) sigue valiendo para estados, accesibilidad y personalización de
color y accesorio; lo que la segunda cambia, manda la segunda.

## Base que no se reabre (14-nov-2026)

Se hace después de la 2.3, personalizable, en SwiftUI nativo con prototipo medido y Rive como plan B. El roadmap la
pone en la 2.5 junto a las rachas.

## Lo que decidió Jürgen el 14-dic-2026 (13:47, en la card de las primeras maquetas)

- **Dos formas vivas:** la Gota y la Moneda siguen abiertas. La Gota es más bonita y elegante; la Moneda habla de dinero.
- **Bien presente en IA, PRO y Grupos:** todo lo de IA, todo lo PRO y Grupos lo comunica la mascota o aparece en ello, no
  apenas un poco. Esto reemplaza el comportamiento «discreta» que recomendaba la primera vuelta para esos tres frentes.
- **Más lugares que los siete del 14-nov.**
- **Nombre: «Yala IA»**, sin un nombre aparte. Los diez nombres de la primera vuelta (Yali incluido) quedan descartados.

## Variante recomendada en la segunda vuelta (por defecto, hasta que Jürgen elija)

- **Forma:** Gota (la Gota alcancía afinada) en toda la app. Una sola forma; mezclar rompe el reconocimiento.
- **IA · «Cara de Yala IA»:** la mascota es el avatar del chat y aparece al escuchar (voz), pensar, proponer, crear con el
  asistente, en el resultado y en el error. Todo lo que hizo la IA (registros, categorías, presupuestos) lleva la
  insignia: la mascota diminuta con la chispa de cuatro puntas; al tocarla dice qué hizo y cómo cambiarlo.
- **PRO · «Presenta»:** insignia Pro con la mascota en todo lo Pro; presenta la oferta y explica cada función Pro una
  vez; gracias una vez al suscribirse; cosmética Pro (accesorios de temporada). Nunca en la hoja de cobro de Apple, al
  cancelar ni con cuentas atrás.
- **Grupos · «Presente»:** crear, invitar, dividir, saldos con la balanza (cuenta, no juzga; nunca señala a quién debe;
  sin rojo) y «Cuentas claras». Color por defecto para todos en Grupos. Lo que se comparte habla en tercera persona.
- **Nombre:** «Yala IA», sin poder cambiarlo. Personalización: color y accesorio, no el nombre.
- **Lugares (28):** los siete del 14-nov (vacíos, errores, primer registro, Bandeja al día, presupuestos, Yala IA
  pensando, Ajustes) más bienvenida, Primeros pasos, permiso de avisos, avisos de banco, registro por voz o texto,
  borradores de la IA en la Bandeja, chat de Yala IA, Yala IA propone registros, crear con el asistente, estadísticas con
  IA, hitos, oferta Pro, función Pro, Grupos (empezar, grupo creado e invitar, saldos, saldar), carga y sincronización,
  avisos push (firmados «Yala IA» cuando los escribe la IA), Live Activity de la IA y widget (después, con las rachas).
- **Estados (20):** los diez de la primera vuelta más bienvenida, permiso, escucha, propone, lo hizo Yala IA, Yala IA no
  pudo, insignia Pro, cuenta sin tomar partido, cuentas claras, invita, sincronizando e hito.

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

1. Jürgen elige en el artifact de la segunda vuelta.
2. Si elige la Moneda, revisar el parecido con monedas con cara de juegos y bancos.
3. Revisión legal de «Yala IA» como nombre de la función (hay una marca «YALA» de un tercero en la clase 36 de INDECOPI).
4. `/spec` sobre este ticket con lo elegido.
