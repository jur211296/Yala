---
id: 2026-12-29-paridad-avisos-y-silencio
status: done
priority: medium
area: "web, app, inbox, settings"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Logic/Avisos24/Ajustes24.swift
  - webapp/src/client/app/ajustes/CorreoYAlertas.tsx
  - webapp/src/client/i18n/areas/correoAlertas.ts
  - webapp/src/worker/escrituraAlertas.ts
  - webapp/src/worker/lecturas/alertas.ts
---
# Paridad app y web: Avisos: la lista nueva y horas de silencio

**Qué gana la persona.** La web enseña los mismos interruptores que el iPhone.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-avisos-y-silencio`: ahí está cada diferencia con su captura.

## Arreglos

### La lista de avisos es otra (AJU-12, media)

- **En el iPhone:** Un interruptor general y los avisos por lo que cuentan: gastos por revisar, pagos, tarjetas, grupos, deudas, presupuesto superado, avisos inteligentes y «Si hoy no anotaste nada».
- **En la web:** La lista anterior: recordatorios, reportes, sistema y personalizados. Faltan el interruptor general, gastos por revisar, tarjetas, deudas, presupuesto superado, avisos inteligentes y préstamos.
- **Arreglo:** Llevar a la web los mismos grupos y nombres.
- **Nota:** Antes hay que comprobar cuáles de los interruptores nuevos viajan a la nube; los que no, hay que sincronizarlos en la app.
- **Código iPhone:** `Yala/App/Views/Settings/NotificationsSettingsView.swift:165`, `Yala/App/Views/Settings/NotificationsSettingsView.swift:178`, `Yala/App/Views/Settings/NotificationsSettingsView.swift:186`, `Yala/App/Views/Settings/NotificationsSettingsView.swift:193`, `Yala/App/Views/Settings/NotificationsSettingsView.swift:200`, `Yala/App/Views/Settings/NotificationsSettingsView.swift:226`, `Yala/App/Views/Settings/NotificationsSettingsView.swift:180`, `Yala/App/Views/Settings/NotificationsSettingsView.swift:204`, `Yala/App/Logic/Avisos24/Ajustes24.swift:64`
- **Código Web:** `webapp/src/client/app/ajustes/CorreoYAlertas.tsx:539`, `webapp/src/worker/lecturas/alertas.ts:21`, `webapp/src/client/i18n/areas/correoAlertas.ts:95`, `webapp/src/client/app/ajustes/CorreoYAlertas.tsx:486`

### No hay horas de silencio (AJU-13, media)

- **En el iPhone:** Eliges desde y hasta qué hora no suena nada.
- **En la web:** No existe.
- **Arreglo:** Añadirlas junto con la nueva lista de avisos.
- **Código iPhone:** `Yala/App/Views/Settings/NotificationsSettingsView.swift:248`, `Yala/App/Views/Settings/NotificationsSettingsView.swift:254`, `Yala/App/Views/Settings/NotificationsSettingsView.swift:249`, `Yala/App/Logic/Avisos24/Ajustes24.swift:21`
- **Código Web:** `webapp/src/client/app/ajustes/CorreoYAlertas.tsx:539`, `(sin equivalente) webapp/src/client/app/ajustes/CorreoYAlertas.tsx:486`

### Las mismas alertas tienen otro nombre y otro orden (BAN-37, baja)

- **En el iPhone:** «Notificaciones», «Si hoy no anotaste nada», «Pagos automáticos y vencimientos»; los reportes, en «En la Bandeja, sin sonar».
- **En la web:** «Cierre del día», «Pagos planificados»; en secciones Recordatorios, Reportes, Sistema y Personalizados, sin decir que muchas ya no suenan.
- **Arreglo:** En la web: usar los nombres y grupos de la app.
- **Código iPhone:** `Yala/App/Views/Settings/NotificationsSettingsView.swift:184`, `Yala/App/Views/Settings/NotificationsSettingsView.swift:209`, `Yala/App/Views/Settings/NotificationsSettingsView.swift:275`
- **Código Web:** `webapp/src/client/app/ajustes/CorreoYAlertas.tsx:486`, `webapp/src/client/i18n/areas/correoAlertas.ts:21`

### El editor de alertas se comporta distinto (BAN-38, baja)

- **En el iPhone:** Enseña el próximo envío; al cambiar el día ajusta la hora (lunes 7:00, domingo 21:00); una nueva empieza a las 12:00; con «Solo gastos» esconde saldo e ingresos; elección amplia de ícono y color.
- **En la web:** Sin próximo envío; no ajusta la hora; una nueva empieza a las 20:00; siempre los cuatro datos; 10 íconos.
- **Ejemplo, y prueba de cierre:** Creas una alerta sin tocar la hora: en la app suena a las 12:00 y en la web, a las 20:00.
- **Arreglo:** En la web: hora de fábrica 12:00, próximo envío y esconder saldo e ingresos con «Solo gastos».
- **Código iPhone:** `Yala/App/Views/Settings/NotificationEditorSheet.swift:257`, `Yala/App/Views/Settings/NotificationEditorSheet.swift:482`, `Yala/App/Views/Settings/NotificationEditorSheet.swift:657`, `Yala/App/Views/Settings/NotificationEditorSheet.swift:387`
- **Código Web:** `webapp/src/client/app/ajustes/CorreoYAlertas.tsx:646`, `webapp/src/client/app/ajustes/CorreoYAlertas.tsx:749`, `webapp/src/client/app/ajustes/CorreoYAlertas.tsx:494`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-31, YAL-884)

- **AJU-12:** la web tiene los mismos avisos que el iPhone, con sus grupos y nombres, y el interruptor general. De los del iPhone, siete no salían del teléfono (general, gastos por revisar, tarjetas, préstamos, avisos inteligentes, silencio y sus horas): ahora viajan con la cuenta.
- **AJU-13:** horas de silencio en la web, con su desde y su hasta. Quien calla es el teléfono.
- **BAN-37:** nombres y grupos de la app; los informes están en «En la Bandeja, sin sonar».
- **BAN-38:** una alerta nueva empieza a las 12:00 en los dos lados; la hora sigue al día elegido; con «Solo gastos» no se ofrecen saldo ni ingresos; los íconos son los de la app. «Próximo envío» ya estaba hecho (YAL-876).

Falta aplicar `webapp/supabase/web9_32_paridad_avisos.sql` (lo hace Dan). Hasta entonces la web enseña los avisos y, al cambiar uno, dice que aún no se puede.

Pruebas: `webapp/test/paridad3-avisos-ia/` y `YalaTests/Paridad3AvisosIa/`.
