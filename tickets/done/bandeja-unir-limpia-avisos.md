---
id: bandeja-unir-limpia-avisos
status: done
priority: high
area: "bandeja, live-activities, notificaciones"
created: 2026-12-22
updated: 2026-12-22
card: YAL-716
source: "Jürgen, 22-dic-2026: pagó con Apple Pay, unió el duplicado del correo con «Es el mismo», aprobó y quedó el aviso del otro"
---

# Bandeja: unir dos gastos limpia todas las tarjetas, los avisos y el servidor

## Qué cambia para la persona

Unir dos gastos con «Es el mismo» es definitivo. Se van las tarjetas de la pantalla bloqueada y las notificaciones de los
dos, y al guardar, descartar o borrar el gasto unido no vuelve a salir nada del otro, aunque algo suyo llegara tarde.

## Por qué quedaba

- Al resolver el gasto unido, Yala solo limpiaba lo del que se quedó. Lo del absorbido seguía con su propia clave.
- El servidor se enteraba por el lado del correo, no por el de Apple Pay, y podía mandar su notificación única.
- Buscar la clave del absorbido en el registro de unión no bastaba: ese registro guarda la fecha en milisegundos y, en la
  mitad de los casos, la fecha vuelve con un último dígito distinto y la clave ya no coincide.

## Qué se tocó

- `Yala/Services/DraftService.swift`: `draftKeys` suma las claves de los absorbidos (`ClavesDeAbsorbidos`, con las fechas
  vecinas que cubren ese redondeo). La usan aprobar, transferir, descartar, borrar y los lotes.
- `Yala/App/Logic/LiveActivities24/LiveActivities24Gestor.swift`: el cierre avisa al servidor también por Apple Pay
  (`LiveActivities24CierreBandejaLogica.paraElServidor`), con el mismo tope de 10 minutos que el correo.
- `Yala/App/Views/Inbox/InboxView.swift`: «Es el mismo» retira las notificaciones de los dos en el acto.
- `gateway/` no se tocó: el servidor ya aceptaba ese aviso.

## Pruebas

- `YalaTests/BandejaUnirLimpiaAvisos/`.
- iPhone 14 de QA (iOS 27.2.1), Yala Dev con datos de prueba, 22-dic. Con dos tarjetas reales, una notificación agendada y
  otra entregada: tras «Es el mismo», 0 tarjetas y 0 notificaciones. Se simuló que llegaban tarde la tarjeta y el aviso del
  correo ya unido; al aprobar, 0 y 0, con un solo gasto y ningún pendiente, y con una fecha que cambió al guardarse.
- Sin medir en el teléfono: la respuesta del servidor (la corrida de prueba no le habla) y un pago real con Apple Pay.
