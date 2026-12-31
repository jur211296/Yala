---
id: 2026-12-28-web-panel-sin-cuentas-manda-al-iphone
status: done
priority: low
area: web
created: 2026-12-28
updated: 2026-12-30
source: Encontrado en la pieza 13 del rediseño de Yala web (YAL-813).
---
# App web: el Panel de una cuenta vacía manda a crear las cuentas en el iPhone

**Qué pasa.** Sin cuentas, el Panel usa `t.app.sinCuentas`, que dice que se crean en el iPhone. En la web ya se pueden crear, y la pantalla Cuentas lo ofrece.

**Qué hacer.** Que el Panel use el mismo aviso que Cuentas (`Vacio` con `vacioTitulo` y `vacioTexto` de `i18n/areas/cuentas.ts`) y lleve a «Nueva cuenta».

## Resolución (2026-12-30, YAL-882)

Resuelto con PANEL-48: el Panel ofrece «Crear cuenta» ahí mismo, en el celular y en la computadora.
