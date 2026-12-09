---
id: 2026-12-04-espera-al-cerrar-sesion-tras-vaciar-datos
status: done
priority: medium
area: "sign-out, cloud"
created: 2026-12-04
updated: 2026-12-04
card: tablero-pulido-2-3-1-favorito-marcado-al-cerrar-xrcy
source: "encargo pulido 2.3.1 (barrido de QA de 2.3.1)"
---

# Cerrar sesión justo después de vaciar los datos se queda en «Un momento más» unos 2,5 min

Del barrido de QA de 2.3.1. No se pierde nada, pero parece colgado.

## Hecho cuando

Medido. Si se puede acortar sin riesgo, se acorta; si no, el aviso dice qué pasa, en llano, traducido y con progreso. Regla firme: no cerrar antes de que lo borrado haya subido ni descartar cambios sin subir.

## Resolución

No se acortó. En el simulador no se puede medir: falta el secreto de staging que pide App Attest. Por el código, cada intento hace 20 vueltas de subida (250 ms cada una) y, si queda algo pendiente, sale el aviso pasajero. Acortar la espera exigiría cerrar con cambios sin subir, que es justo lo que la regla prohíbe. Lo que cambia es el aviso: dice que se están guardando los últimos cambios para no perder nada, que con muchos cambios puede tardar un par de minutos, y cuántos cambios faltan por subir cuando se pueden contar. No promete segundos. Va en los 16 idiomas (`settings.signOutPendingMessage`, `settings.signOutPendingProgress`). La medida en el iPhone queda en `2026-12-04-medir-espera-cierre-sesion-en-iphone`. Prueba: `YalaTests/Pulido231Hallazgos/EsperaCierreSesionProgresoTests`.
