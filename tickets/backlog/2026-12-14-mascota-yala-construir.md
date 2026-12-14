---
id: 2026-12-14-mascota-yala-construir
status: backlog
priority: medium
area: design-system
created: 2026-12-14
updated: 2026-12-14
source: Maquetas del 14-dic-2026 (card YAL-438, https://linear.app/yala-pe/issue/YAL-438/mascota-donde-va-como-se-mueve-su-forma-y-su-nombre-maquetas). Card de construcción YAL-439 (https://linear.app/yala-pe/issue/YAL-439).
---
# Mascota: construir la que elijas en las maquetas

Card: [YAL-439](https://linear.app/yala-pe/issue/YAL-439). Viene de [YAL-438](https://linear.app/yala-pe/issue/YAL-438/mascota-donde-va-como-se-mueve-su-forma-y-su-nombre-maquetas).

**Espera a Jürgen.** Elige en el artifact
https://claude.ai/artifact/3MLc72AsxtckvH5BeMyrAq (fuente: `docs/propuestas/2026-12-14-mascota-yala/`). Lo que guarde ahí
manda sobre este ticket. Mientras no elija, vale la variante recomendada de abajo.

## Base que no se reabre (14-nov-2026)

Se hace después de la 2.3, estilo Gota y personalizable, en siete sitios, con nombre elegido tras revisar marcas, en
SwiftUI nativo con prototipo medido y Rive como plan B. El roadmap la pone en la 2.5 junto a las rachas.

## Variante recomendada (por defecto)

- **Forma:** C · Gota alcancía. La gota del 7-dic con una ranura arriba: los registros «entran» por ahí. Responde a la duda
  de que la gota no habla de dinero sin cambiar de personaje.
- **Comportamiento:** discreta. Una burbuja por pantalla y por sesión como mucho; si se ignora dos veces seguidas en un
  sitio, se calla siete días. Nunca en el Panel, encima de un importe, con el teclado abierto ni durante Primeros pasos.
  No manda notificaciones ni pide nada a cambio de un premio.
- **Sitios:** los siete — pantallas vacías, errores que no son tuyos, primer registro, Bandeja al día, presupuestos
  (cerca y pasado), Yala IA (pensando) y Ajustes › Personalización › Mascota.
- **Extras, fuera de los siete:** widget después, con las rachas de la 2.5; Live Activity no; Grupos después de que
  funcione en lo personal.
- **Estados:** reposo, saludo, primer registro, presupuesto cerca, presupuesto pasado, error sin culpar, ayuda, pensando,
  meta lograda (con las metas de la 2.4) y en pausa. Cada animación dura 1-3 s y luego se queda quieta.
- **Personalización:** color (ocho de la paleta), accesorio (cuatro o ninguno), nombre propio y dónde aparece, gratis.
  Accesorios de temporada como Pro más adelante, con las rachas.
- **Nombre:** Yali, **sujeto a que un abogado de marcas lo revise** antes de usarlo en público. La revisión rápida del
  14-dic (no es asesoría legal) está en el artifact.

## Qué tiene que cumplir

- Se apaga entera en Ajustes › Personalización › Mascota y por sitio; mantenerla pulsada lleva ahí.
- Reducir movimiento: cambia de cara sin animar.
- VoiceOver: la mascota es decoración; la burbuja se lee como texto normal y sus botones tienen nombre.
- Texto grande: la burbuja crece y baja a su línea; la mascota no pasa de 64 pt y, si no cabe, se esconde.
- Con «Ocultar montos» puesto, no dice cifras.
- Nada depende solo del color; el presupuesto pasado no usa rojo.
- Rendimiento: prototipo medido en el iPhone 14 antes de llenar los siete sitios. Sin vidrio dentro de listas que se
  desplazan (regla de `.claude/rules/swiftui-ds.md`).

## Antes de construir

1. Jürgen elige en el artifact.
2. Revisión legal del nombre elegido. Ojo: en INDECOPI hay una marca «YALA» de un tercero en la clase 36; y Yalitto se
   parece a Yapito, la mascota de Yape.
3. `/spec` sobre este ticket con lo elegido.
