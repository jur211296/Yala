---
id: liveactivity-canales-base-y-retiro
status: done
priority: high
area: "live-activities, gateway, correo-del-banco"
created: 2026-12-24
updated: 2026-12-24
card: YAL-760
source: "Jürgen, 24-dic-2026: dos tarjetas del correo (Pvea, S/ 66.68 y S/ 513.65) pegadas pasados los 5 minutos en la build 8"
---

# Servidor: preparar los canales de difusión y retirar bien la tarjeta del correo

Pieza 1 de 2. La pieza 2 (YAL-761) abre y cierra las tarjetas por canal. Diseño y mediciones:
`docs/propuestas/live-activity-canales-ios18/propuesta.md`.

## Qué cambió

- **Cliente de canales** (`gateway/src/push/apnsCanales.ts`): crear, leer, listar, borrar y enviar. Ninguna tarjeta lo usa aún.
- **Ruta de diagnóstico** `POST /v1/debug/canales`: solo fuera de producción, con el secreto de desarrollo.
- **Migración `0012`**: `canal_id` y `cierre` en `correo_tarjeta`. `cierre` permite contar las tarjetas que se quedan sin permiso.
- **El cierre por token** lleva ahora el estado de la tarjeta y una fecha de retiro una hora en el pasado. Antes iba sin estado
  y con la fecha de ese momento. La tarjeta de Apple Pay repetida tenía el mismo fallo, y su cierre a los 5 minutos la misma
  fecha: arreglados también.
- **La cuenta por el banco**: si la IA lee «Sip», deja la cuenta vacía y solo una cuenta se llama así, se propone esa.

## Lo que esto no arregla

Con Yala cerrada deslizándola, el permiso de cierre sigue sin llegar y la tarjeta se queda en pantalla hasta que Yala se abre.
Eso lo resuelve la pieza 2.

## Al desplegar

1. Aplicar la migración 0012 en staging y desplegar staging. Si se despliega antes de migrar, el cierre y el aviso salen
   igual, pero no se cuenta el resultado.
2. Llamar a `/v1/debug/canales` en staging. Con `ok: true`, la pieza 2 puede seguir.
3. Aplicar la migración en producción y desplegar.
