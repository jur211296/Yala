---
id: 2026-12-08-notificaciones-2-4-parte-1
status: done
priority: high
area: notifications
created: 2026-12-08
updated: 2026-12-08
card: tablero-notificaciones-2-4-construir-el-diseno-e-d8xd
source: encargo 2026-12-08-notificaciones-desde-cero-2-4-parte-1 (propuesta B1 elegida por Jürgen)
---
# Notificaciones 2.4, parte 1: solo suena lo que pide algo, silencio de noche y avisos en la Bandeja

Diseño: `docs/propuestas/notificaciones-2-4/` (artifact de la elección). Lo que falta: parte 2 (vista ampliada del
aviso del pago automático, con chips de cuenta y subcategoría) y parte 3 (reloj de la deuda atrasada).

## Qué cambia para quien usa Yala

- Con los ajustes de fábrica suenan solo los avisos que piden algo: en el día de ejemplo del artifact, 8 de 15.
- Lo informativo (informes, presupuesto por debajo del 100 %, actividad del grupo que no te toca, «te pagaron», pagos en
  N días) llega sin sonar y se guarda 30 días en **Bandeja › Avisos**, sección fija arriba de «Pendientes», con punto de
  no leído, «Ver los N» y «Descartar».
- **Horas de silencio** de 22:00 a 7:00 por defecto, editables. Lo que llega de noche espera a las 7:00 y llega sin sonar.
- **Perfil › Notificaciones**: interruptor general «Avisos de Yala», lista corta de lo que suena, horas de silencio y
  los recordatorios que van a la Bandeja. Con las notificaciones de iOS apagadas, aviso arriba con «Abrir Ajustes».
- El pago automático avisa cuando su borrador está listo. Tocar el aviso abre ese borrador. Con el borrador completo,
  el aviso ofrece «Aprobar» (pide Face ID si el teléfono está bloqueado), «Recordar en 1 hora» y «Cambiar en Yala»; si
  le falta la cuenta o la subcategoría, o el pago es de importe variable (el monto aún es una estimación), solo
  «Completar en Yala».

## Dónde vive

- Lógica pura: `Yala/App/Logic/Avisos24/` (tipo y nivel de cada aviso, decisión con ajustes y hora, silencio,
  clasificación de lo que llega sin tipo, migración, avisos guardados, siembra de XCUITest).
- Vistas: `Yala/App/Views/Inbox/Avisos24/` y `NotificationsSettingsView`.
- Textos: `Avisos24.strings` en los 16 idiomas (no toca `Localizable.strings`).
- Servidor: `gateway/src/groups/notice.ts` (`groupNoticeApsFields`), sin conectar ni desplegar: ver «Para Dan» en
  `docs/propuestas/notificaciones-2-4/NOTA.md`.

## Pruebas

- Unit: `YalaTests/Avisos24/Avisos24LogicaTests`.
- En XCUITest, Bandeja › Avisos empieza vacía en cada lanzamiento (`Avisos24Siembra.vaciarAlArrancarPruebas`): el
  archivo vive en el App Group y sobrevive de una prueba a la siguiente.
- XCUITest: `YalaUITests/Avisos24/Avisos24UITests`.
- Gateway: `gateway/test/groups.avisos24.test.ts`.
- iPhone 14 (no bloquea el merge): acciones con el teléfono bloqueado (Face ID en «Aprobar») y un push de Grupos de
  noche, este último tras el despliegue de Dan.
