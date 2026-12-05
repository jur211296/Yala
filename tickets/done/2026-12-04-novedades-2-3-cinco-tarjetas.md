---
id: 2026-12-04-novedades-2-3-cinco-tarjetas
status: done
priority: medium
area: "whats-new"
created: 2026-12-04
updated: 2026-12-04
card: tablero-novedades-de-2-3-x-cinco-tarjetas-sin-la-er0w
source: "decisión de Jürgen del 4-dic-2026 (18:49), lote pulido-web-textos-y-capturas"
---

# Novedades de 2.3.x: cinco tarjetas, sin la del iPhone Duo

Quien actualiza a 2.3.x veía ocho tarjetas, la primera el iPhone Duo. Jürgen decidió el 4-dic dejar cinco, en este
orden: «Tus cuentas, como tarjetas», «Grupos más fáciles», «Cuánto puedes gastar hoy», «Registros más ágiles» y una
general nueva, «Y mucho más» (nota de salud, gastos hormiga y ocultar montos, más «cientos de mejoras»).

## Hecho

- `WhatsNewConfig.version2_3` y `L10n.Novedades23.claves` con las cinco; la nueva lleva `sparkles` en rosa.
- `novedades23.more.*` en los 16 idiomas, con el vocabulario que cada uno ya usaba en las tarjetas que salen; borradas
  `duo`, `health`, `ant` y `hide` (nada más las usaba).
- Pruebas: `PulidoWebCapturas231/Novedades23CincoTarjetasTests` (claves, orden, textos, idiomas); ajustadas
  `NovedadesPanelNotaTests` (cuenta cinco y ninguna nombra el Duo) y `WhatsNewLaunchUITests` (primera tarjeta).
- Capturas antes y después de la hoja en el simulador (es-419), en la evidencia del cierre.
