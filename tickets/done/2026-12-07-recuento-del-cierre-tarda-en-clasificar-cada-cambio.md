---
id: 2026-12-07-recuento-del-cierre-tarda-en-clasificar-cada-cambio
status: done
priority: low
area: "cloud-sync, sign-out, performance"
created: 2026-12-07
updated: 2026-12-16
owner: frank
card: tablero-cerrar-sesion-tarda-en-ensenar-subiendo-gvbi
source: "lote «cierre de sesión y pruebas» de 2.3.1 (7-dic-2026), medido en YalaTests/CierreSesion231/RecuentoSinCongelarTests"
---

# Cerrar sesión tarda en enseñar «Subiendo tus cambios a iCloud» con mucho historial

## Qué le pasa a quien usa Yala

Desde el lote «cierre de sesión y pruebas» de 2.3.1 la app ya no se congela mientras cuenta los cambios sin subir: el
historial se lee en otro hilo. Pero la tarjeta «Subiendo tus cambios a iCloud» sale cuando termina esa lectura, y con
mucho historial sin ancla (el simulador, o un teléfono cuyo espejo nunca terminó un export) tarda: mientras, se ve el
pie gris de «Cerrando sesión…» y la espera de 45 s empieza después.

## Qué se midió (Max, iPhone 17 Pro, iOS 27.2, 7-dic-2026)

Historial de 6.000 altas y 3.000 cambios (301 transacciones, 9.000 cambios), sin ancla:

- traer el historial (`fetchTransactions`): **11 ms**;
- recorrer sus cambios (`changes.count`): **0,04 ms**;
- el recuento entero: **~12 s**. El resto, ~1,3 ms por cambio, está en clasificarlos
  (`PersonalExportPendingCounter.HistoryTally.add` y `finish`).

## Causa probable (inferida, sin perfilar)

El nombre del atributo se saca con `String(describing: keyPath)` (`attributeName`) en cada actualización, y la
comparación con `appMaintainedAttributes` hashea `AnyKeyPath`. Ninguna de las dos está medida por separado.

## Hecho cuando

Con 9.000 cambios la lectura de fondo tarda menos de 1 s, sin cambiar qué cuenta como pendiente: los tests del contador
(`PersonalExportPendingCounterTests`, `CerrarSesionCuentaVaciaTests`, `InstalacionNuevaSinCambiosFalsosTests`,
`YalaTests/CierreSesion231/`) en verde.

## Resuelto el 2026-12-16 (YAL-488)

La causa probable era la buena: perfilado dentro de la app, casi todo el tiempo estaba en `String(describing: keyPath)`.
`PersonalExportPendingCounter.attributeLabel` recuerda el nombre de cada atributo. Con los mismos 9.000 cambios, el recuento
entero pasa de ~12 s a 27 ms y cuenta lo mismo. Los 33 casos de las suites del contador, en verde. Lo fija
`RecuentoSinCongelarTests.attributeNames_areDescribedOnce_notPerChange` (cae sin el recuerdo).
