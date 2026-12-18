---
id: 2026-12-17-web-app-paridad-5-grupos-completo
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-18
card: YAL-586
source: encargo 2026-12-18-web-app-paridad-5-grupos-completo (parte 5 de 9 de la paridad de Yala web con iOS)
---
# Yala web paridad 5/9: gestionar Grupos, sus gastos, pagos y miembros

Hasta hoy la web podía mirar un grupo, añadir un gasto, apuntar un pago e invitar. Ahora también lo gestiona como el
iPhone. «Nuevo grupo» en la lista crea uno con nombre, tu nombre en él, moneda, icono y color, y lo abre. «Ajustes del
grupo» cambia nombre, icono, color y moneda (quien administra), tu nombre, y deja archivar, desarchivar o salir. En la
hoja de un gasto aparecen «Editar» y «Eliminar», y cada pago tiene su papelera. Quien administra ve las solicitudes
pendientes (Aprobar o Rechazar), puede quitar a un miembro y ve los enlaces de invitación vivos para copiarlos o
revocarlos. Todo lo que no se deshace pide confirmación, con el texto de la app.

## Qué quedó

- **SQL (sin aplicar)**: `webapp/supabase/web7_02_grupos_gestion.sql` y `web7_02_rollback.sql`. Once funciones cerradas,
  SECURITY DEFINER, solo para `yala_web`, sin ningún permiso de tabla. Delegan en las RPC de la app (`create_group`,
  `approve_member`, `remove_member`, `leave_group`, `update_member_display_name`) y en `apply_group_delta`, y llevan
  dentro las reglas de la app: un pago confirmado posterior bloquea borrar el gasto, el saldo inicial no se toca,
  archivado solo se desarchiva, y editar es todo o nada (`yala_conflict`). Termina con su bloque de verificación.
- **Gateway**: `WebGroupsWriter` con once operaciones nuevas (`gateway/src/web/groupsWriter.ts` y `worker.ts`).
  Aviso push al grupo al editar o borrar gastos y pagos y al ajustar el grupo.
- **Worker**: diez rutas `POST /api/grupos/{nuevo,ajustes,gasto-editar,gasto-borrar,pago-borrar,miembro-aprobar,
  miembro-quitar,salir,mi-nombre,enlace-revocar}` y `GET /api/grupos/invitaciones`. El detalle trae `pendientes`,
  `soyAdmin`, `puedeGestionar`, icono y color. Con un gateway anterior las rutas responden «escritura apagada».
- **Página**: `GrupoGestion.tsx` (hojas y piezas nuevas) integrado en `Grupos.tsx` y `GastoGrupo.tsx`, estilos en
  `grupos-detalle.css`. Textos `tGestion` en 16 idiomas, con el copy de la app donde existe.
- **Pruebas**: `gateway/test/web-groups-writer.test.ts` (27), `webapp/test/paridad/grupos-gestion.test.ts` (16) y
  `webapp/test/paridad/sql/grupos_gestion.sh`, que aplica web7_02 sobre el molde de Grupos de staging en un Postgres
  local y prueba crear, ajustar, editar, borrar, miembros, enlaces, archivado y permisos (no corre en `npm test`).

## Diferencias con el iPhone, a sabiendas

- Editar un gasto con reparto no igual conserva sus cuotas mientras no cambie el importe ni quién participa; si cambia,
  pasa a partes iguales y la hoja lo avisa. La web no edita porcentajes ni partes.
- Los interruptores del grupo («Menos pagos entre ustedes», una sola moneda, quién invita) siguen solo en el iPhone.
- El saldo inicial no se edita ni se borra desde la web.

## Para activarlo (Dan)

1. Aplicar `webapp/supabase/web7_02_grupos_gestion.sql` en staging, después de web3_02. Debe terminar con
   «web7_02 OK». No lleva ids de cliente, así que el mismo fichero vale para producción.
2. Desplegar el gateway antes que la página: con un gateway viejo las rutas nuevas responden «escritura apagada»;
   sin web7_02 en la base, el gateway responde «apagada» (404 de PostgREST).
3. Desplegar Worker y página, el deploy de siempre.
4. Marcha atrás: `web7_02_rollback.sql` (deja web3_02 entera).
