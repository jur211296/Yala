---
id: 2026-12-17-web-app-paridad-8-correo-bancos-y-alertas
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-18
card: YAL-589
source: encargo 2026-12-18-web-app-paridad-8-correo-bancos-y-alertas (parte 8 de 9 de la paridad de Yala web con iOS)
---
# Yala web paridad 8/9: correo del banco, reglas de captura y notificaciones

Hasta hoy la web no tocaba nada de esto. Ahora Ajustes tiene dos filas nuevas, como la app:

- **«Correo del banco»** enseña la dirección `auto+…@yalainbox.com` para copiarla, o la crea si la persona aún no la
  tiene. También muestra el código o el enlace con que Gmail pide confirmar el reenvío, los pasos para configurarlo y
  las reglas de captura de cada cuenta (añadir, editar y quitar). Lo que Yala lee de esos correos llega a la Bandeja
  del iPhone, y la hoja lo dice.
- **«Notificaciones»** lista los recordatorios, reportes y avisos de la app. Desde ahí se encienden y se apagan, se
  cambia la hora y lo demás que cada tipo deja cambiar, y se crean o borran recordatorios propios. Los avisos los sigue
  programando el iPhone cuando recibe el cambio.

Textos en los 16 idiomas, con el copy de la app donde existe.

## Qué quedó

- **SQL (sin aplicar)**: `webapp/supabase/web7_04_notificaciones_escritura.sql` y su marcha atrás. Tres funciones
  SECURITY DEFINER solo para `yala_web` (`web_list_notification_items`, `web_upsert_notification_item` y
  `web_delete_notification_item`) que empiezan por `web_personal_write_guard()` y escriben por `web_personal_apply`. La
  base comprueba qué deja cambiar cada tipo: nombre, ícono y borrar solo en los propios; texto en los recordatorios;
  días en el resumen diario y los propios; reporte en los tres resúmenes; y nunca el tipo ni la fecha de creación. Se
  probó contra un Postgres local en los dos órdenes con web7_01 (`webapp/test/paridad/sql/alertas.sh`, 63
  comprobaciones).
- **Gateway**: entrada interna `WebMailSettings` (`gateway/src/web/mailSettings.ts`), solo para tokens `yala_web` y
  tras `WEB_MAIL_SETTINGS = "on"`. Reusa `getOrCreateAddress`/`getAddressByUser` sin tocar las rutas del iPhone.
- **Worker**: `/api/correo/estado`, `/api/correo/activar` y `/api/correo/reglas` (`correoBanco.ts`, las reglas por
  `web_upsert_account`) y `/api/alertas/listar`, `guardar` y `borrar` (`escrituraAlertas.ts`). Binding nuevo
  `GATEWAY_WEB_MAIL` en staging y producción.
- **Página**: `ajustes/CorreoYAlertas.tsx` y dos filas en `Configurar.tsx`.
- **Pruebas**: `webapp/test/paridad/correo-alertas.test.ts` (26) y `gateway/test/web-mail-settings.test.ts` (9).

## Diferencias con el iPhone, a sabiendas

- La guía paso a paso por proveedor (Gmail, Outlook e iCloud con sus botones) no está: la web da los tres pasos y la
  confirmación de Gmail.
- Las reglas de captura se escriben como las escribe la app y conservan las que una versión más nueva añada, pero el
  aviso de «ya tienes esta regla en otra cuenta, ¿la paso?» no existe: la web solo mira dentro de la cuenta.
- La web ofrece 10 íconos para un recordatorio propio; uno elegido en el iPhone que no esté entre ellos se conserva.
- Las alertas de presupuesto no se configuran desde esta hoja.
