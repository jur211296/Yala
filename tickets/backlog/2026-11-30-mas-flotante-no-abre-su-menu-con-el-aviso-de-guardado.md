---
id: 2026-11-30-mas-flotante-no-abre-su-menu-con-el-aviso-de-guardado
status: backlog
priority: medium
area: "panel, nuevo registro, pruebas de interfaz"
created: 2026-11-30
updated: 2026-11-30
source: "gate del pulido 2.3 (30-nov-2026): rojo que también cae en origin/2.3"
---
# El primer toque al «+» flotante no abre su menú con el aviso de guardado en pantalla

`TransactionFormDecided02UITests.test_afterThreeRecords_thePlusTakesTheFirstTapWithTheNoticeVisible` cae en el iPhone 17
Pro (iOS 27.2): «El primer toque al «+» no abrió su menú con el aviso visible».

## Medido el 30-nov-2026

- 3 de 3 rojos: dos con la rama del pulido 2.3 y uno sobre `origin/2.3` (`c52eabe01e`, tras la build 13) sin ningún
  cambio del pulido. Es previo.
- La captura que adjunta el caso antes del toque enseña el aviso «Guardado · se repetirá cada mes» DEBAJO del «+», no
  encima: el caso toca la parte de arriba del «+» (`dy: 0.1`) y el menú (`fab_manual`) no llega a ser tocable en 3 s.
- Sospecha sin medir: el texto del aviso cambió («se repetirá cada mes», del encargo de recurrentes) y con él su
  posición o su ventana de toques; o el «+» necesita ahora otra espera tras cerrarse el formulario.

## Qué hacer

Correr el caso solo y mirar el vídeo del `.xcresult` del momento del toque; decidir si es la app (el «+» no responde) o
la prueba (toca antes de que el «+» acepte toques). Si no se arregla en 14 días, a la cuarentena (`qa/cuarentena.json`).
