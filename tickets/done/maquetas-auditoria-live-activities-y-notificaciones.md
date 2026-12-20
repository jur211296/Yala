---
id: maquetas-auditoria-live-activities-y-notificaciones
status: done
area: "live-activities, notificaciones, bandeja, gateway"
created: 2026-12-20
updated: 2026-12-20
card: YAL-625
source: "encargo 2026-12-20-auditoria-live-activities-y-notificaciones (Jürgen, decisión t2485u)"
---

# Auditoría de Live Activities y notificaciones de gastos

Este encargo solo audita y propone. No cambió código de la app, de la extensión ni del gateway. Tampoco tocó pruebas ni nada en producción.

**Artifact (privado, porque la organización no permite compartir con enlace):** https://claude.ai/artifact/UWSwuy3ZAavFphoRfz9ewX

La fuente del artifact está en `docs/propuestas/2026-12-20-auditoria-live-activities-notificaciones/` (`index.html`, `capturas/` y `referencias/`).

## Reglas de Jürgen que guían la propuesta (t2485u, 2026-12-20)

- Apple Pay y el correo del mismo gasto dan **una** tarjeta y **una** notificación. Si el segundo aviso trae más datos, actualiza al primero en vez de duplicarlo.
- La tarjeta dura 5 minutos como máximo. Después se va sola y recién entonces sale la notificación clásica, y solo si el gasto no se guardó.
- Si el gasto ya se guardó, no queda ni tarjeta ni notificación.

## Qué se midió

- **El servidor nunca puede cerrar la tarjeta del correo.** En la base de producción hubo 12 tarjetas en 24 h y ninguna tenía su permiso de cierre (0 de 12). A los 5 minutos el servidor manda la notificación igual, y la tarjeta se queda en pantalla, sin botones, hasta 8 h o hasta que se abre Yala. Así se explica Smart Fit, que estuvo 54 min en pantalla.
- **Apple Pay y el correo en el mismo minuto abren dos tarjetas.** El servidor solo calla el correo si Yala registró antes el pago de Apple Pay. Además, el atajo de Apple Pay no mira si ya hay una tarjeta del correo del mismo gasto. Así se explican los dos casos de Granja Azul.
- Causa probable (inferida) de que no lleguen ni el permiso ni el registro: con el iPhone bloqueado, Yala no puede leer su llave de App Attest, y producción exige ese sello.
- **Aprobar o descartar en la Bandeja no cierra las tarjetas.** Tampoco avisa al servidor de que el gasto ya se usó.
- El «Guardar» de la tarjeta de Apple Pay no comprueba repetidos, y el de la tarjeta del correo sí lo hace. Con dos tarjetas en pantalla, el gasto puede guardarse dos veces.
- Los avisos del banco por Live Activity están encendidos en la versión desplegada del gateway, pero `Gateway/wrangler.toml` dice apagado.

## Qué sigue

1. Jürgen elige las 6 decisiones en el artifact.
2. El arreglo va por piezas en la card YAL-628.
3. La diferencia de banderas entre el repositorio y producción va en la card YAL-629.

Las cards anteriores de Live Activities no se movieron.
