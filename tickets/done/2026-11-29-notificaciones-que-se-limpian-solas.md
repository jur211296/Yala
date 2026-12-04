---
id: 2026-11-29-notificaciones-que-se-limpian-solas
status: done
priority: high
area: "notificaciones, bandeja"
created: 2026-11-29
updated: 2026-12-01
source: "pedido de Jürgen del 29-nov-2026 00:23 Lima, entra en 2.3 en el mismo PR que la notificación sin duplicar"
qa-status: needs-testing
qa-notes: logica cubierta por tests; falta verlo en el iPhone 14 con un aviso real del atajo
---
# Avisos que se limpian solos

Pedido, tal cual: «las notificaciones son demasiado persistentes… Las generales deben desaparecer apenas entrar y las de
gastos puntuales deberían desaparecer al interactuar con ellos (aprobar, rechazar, eliminar, etc).»

## Qué se hizo

- **Clasificación pura** (`Yala/App/Logic/NotificacionesQueSeLimpian/`):
  - **Generales** (recordatorios, resúmenes y reportes, «hoy gastaste», alertas de presupuesto, resúmenes de pagos, aviso de
    la tarjeta): fuera de lo ENTREGADO al abrir Yala. Lo agendado no se toca.
  - **De un borrador** (Apple Pay, Siri, correo del banco): fuera, entregado y agendado, cuando el borrador se aprueba, se
    rechaza, se elimina, se une a otro o se guarda editado, desde cualquier sitio. Al abrir se quedan mientras el borrador
    siga pendiente.
  - **No se tocan:** grupos, el aviso antes del cobro de la prueba de Pro, los errores del atajo (`yala.kind = shortcutError`),
    el «Vuelve a Yala completo» del atajo, el aviso de banco de prueba de Yala Dev, los push que no son del correo y los
    avisos viejos de la Bandeja que no dicen de qué borrador son.
- **Identidad del borrador:** el instante de creación exacto (`ClaveBorrador`), sin campo nuevo de CloudKit. Apple Pay y Siri
  avisan antes de que exista el borrador: el aviso lleva su entrada de la cola (`yala.pendingId`, identificador y hilo
  `draft-<entrada>`) y la app apunta entrada → borradores al crearlos (`VinculosDeAvisos`). El push del correo se empareja por
  `mailDraftId` con el localizador que ya existía (`AvisoBancoPush.Localizador`).
- **Dónde se dispara:** al pasar a primer plano (`YalaApp`, un punto; lee solo los pendientes de la Bandeja), tras cada
  guardado de SwiftData con una espera corta (cubre lo resuelto en otro dispositivo, el widget, Siri y la nube), y en
  `DraftService` al aprobar, rechazar, borrar (también en lote) y guardar editado. Best-effort, fuera del guardado.
- `sendNotification` acepta identificador, `userInfo` e hilo opcionales; los demás llamadores no cambian.

## Pruebas

`YalaTests/NotificacionesQueSeLimpian/`: general entregada / agendada, borrador pendiente, aprobado / rechazado / eliminado /
unido / resuelto en otro dispositivo, correo por `mailDraftId`, grupos y prueba de Pro intocables, dos avisos del mismo
borrador, Siri con varios borradores, claves y vínculos.

## Guion de QA en el iPhone 14 (Yala Dev)

1. Con Yala cerrada, haz un pago con Apple Pay (llega «Pago de … por revisar»). Abre Yala: el aviso sigue en el Centro de
   Notificaciones (el borrador está pendiente).
2. Aprueba ese borrador en la Bandeja y baja el Centro de Notificaciones: el aviso ya no está.
3. Espera un recordatorio general (o el resumen del día) y abre Yala: desaparece al entrar.
4. Con un aviso de grupo entregado, abre Yala: el de grupo se queda.

## Cierre de QA (2026-12-01)

Pasó. Evidencia: QA guiado de la 2.3 build 13 en el iPhone 14 (30-nov-2026, Jürgen tocando y Frank midiendo; `~/Claude/entregas/2026-11-30-qa-guiado-2-3-build-13/qa-guiado-2-3-build-13.md`), prueba 4: los avisos de gastos resueltos se limpian solos. Pasó. Sin card propia (entró con la notificación sin duplicar).
