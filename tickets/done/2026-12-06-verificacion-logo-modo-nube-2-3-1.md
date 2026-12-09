---
id: 2026-12-06-verificacion-logo-modo-nube-2-3-1
status: done
priority: medium
area: scheduled-payments
created: 2026-12-06
updated: 2026-12-07
source: encargo «Verificación en dos dispositivos del logo del catálogo elegido a mano en Modo Nube, con la build 4 de 2.3.1»
---
# Verificación del logo del catálogo en Modo Nube con la build 4 de 2.3.1

Comprueba que el logo del catálogo elegido a mano en un pago planificado viaja a otro equipo en Modo Nube, y que el
iPhone 14 queda en la build 4 con los datos de Jürgen intactos. No arregla nada de la app.

## Resultado (7-dic-2026)

- **El logo viaja.** Prueba E2E contra staging con dos almacenes del mismo usuario: elegir, cambiar desde el otro equipo,
  quitar y volver a automático llegan al otro lado; el borrado del pago de prueba, también. Manifest 14 anunciado por
  el Worker.
- **iPhone 14:** Yala 2.3.1 (4) de TestFlight, entra sin pedir sesión y los pagos enseñan su logo. Cero datos `PRUEBA-`.
- **Sin hacer:** el cruce visual entre dos simuladores. Falta la contraseña de Google de `test@yala-app.pe`; decisión del
  bot: opción B (datos con el arnés). Lo visual del logo lo cubre el barrido de 2.3.1 en un solo equipo.

Informe: `docs/qa/verificacion-logo-modo-nube-2-3-1/informe.md`.
