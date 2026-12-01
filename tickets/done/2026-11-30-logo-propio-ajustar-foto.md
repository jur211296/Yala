---
id: 2026-11-30-logo-propio-ajustar-foto
status: done
priority: medium
area: "scheduled-payments, logo propio"
created: 2026-11-30
updated: 2026-11-30
card: tablero-logo-propio-de-un-pago-planificado-poder-t1l9
source: "pedido de Jürgen, 30-nov-2026 8:19 PM: «al meter un logo con imagen, no permite redimensionar y vista previa»"
---

# Logo propio de un pago planificado: ajustar la foto con vista previa antes de guardarla

## Qué pasaba

Al elegir una foto de la galería como logo propio, la app la recortaba sola al cuadrado del centro, la dejaba en
256 × 256 px y la guardaba al instante. No se podía mover ni acercar, ni ver cómo iba a quedar.

## Qué cambia

Tras elegir la foto se abre «Ajustar foto»:

- la foto llena un cuadrado con el círculo del logo marcado; lo de fuera se oscurece;
- se mueve arrastrando y se acerca o aleja pellizcando o con el deslizador (de 1× a 4×); la foto cubre siempre el
  círculo, así que no queda borde vacío;
- debajo, «Así se verá»: el logo redondo junto al nombre del pago, como en la lista;
- «Cancelar» no cambia nada del pago; «Usar» guarda el recorte elegido.

Lo guardado no cambia de forma: el mismo campo (`customLogoData`), 256 × 256 px y JPEG 0,8. Sin cambios de modelo ni
de sincronización (iCloud y Modo Nube). Sin tocar nada, el recorte es el de antes (el cuadrado del centro).

Accesibilidad: el área es un control ajustable («Foto del logo», con el tamaño en porcentaje) y tiene acciones de
VoiceOver para mover arriba, abajo, a la izquierda y a la derecha. Con texto grande la pantalla se desplaza.

Piezas: `Planning/LogoPropio/PagoLogoPropioAjuste.swift` (la cuenta del recorte, compartida por lo que se ve y lo que se
guarda) y `PagoLogoPropioAjusteView.swift` (la pantalla). Textos nuevos en `PagoLogoPropio.strings` de los 16 idiomas.

## Pruebas

- `YalaTests/LogoPropioAjusteFoto/PagoLogoPropioAjusteTests`: el recorte por defecto es el de antes; zoom y movimiento
  dan el cuadrante esperado (foto de cuatro colores); lo guardado sigue en 256 × 256 y JPEG; límites de zoom y de
  movimiento; lo pintado coincide con lo guardado; cancelar no cambia nada y el selector solo escribe la foto al «Usar».
- Simulador (iPhone 17 Pro, iOS 27.2): elegir foto, acercar con el deslizador, arrastrar, «Usar» (la fila pasa a «Tu
  foto» con el recorte) y «Cambiar» → otra foto → «Cancelar» (se queda la anterior). En oscuro, y en claro con texto
  grande.

## Queda para el iPhone

El pellizco con dos dedos sobre una foto real de la galería: el simulador no lo da con dos dedos de verdad.
