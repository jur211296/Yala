---
id: 2026-12-17-auditoria-webapp-post-lotes-exhaustiva
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-17
source: encargo 2026-12-17-auditoria-webapp-post-lotes-exhaustiva (card YAL-555)
---
# Auditoría de Yala web después de los 23 lotes

Los 23 lotes de paridad están mergeados. 8 funcionan bien, 12 quedaron incompletos y 3 tienen algo roto. La web se puede
desplegar a staging; a producción, después de dos lotes de pulido.

- Informe: `docs/web-app/auditoria-post-lotes-2026-12-17/veredicto-y-huecos.md`, con los ocho lotes de pulido.
- Página visual con capturas: `docs/web-app/auditoria-post-lotes-2026-12-17/index.html` y
  https://claude.ai/artifact/Hq2XnFLKiiTEMCDsriym1A.

## Asumido sin preguntar

- «Roto» es una cifra falsa o algo que no se puede usar, aunque la pantalla cargue.
- Un fallo se apunta al lote que lo causó: las pestañas vacías de Estadísticas van al de Cuotas.
- Lo que falta por diseño (crear y editar en la web, Yala IA, pagos) no cuenta como hueco.

## Qué quedó fuera

Cuentas reales, entrar con Apple, Google o QR, Safari, ejecutar el SQL y compilar la app. El fallo de permiso de `web5_01` se
leyó en el archivo; conviene confirmarlo en staging antes de aplicarlo en producción.
