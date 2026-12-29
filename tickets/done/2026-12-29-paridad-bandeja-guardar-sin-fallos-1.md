---
id: 2026-12-29-paridad-bandeja-guardar-sin-fallos-1
status: done
priority: high
area: "web, inbox"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Bandeja.tsx
  - webapp/src/client/app/BandejaDetalle.tsx
  - webapp/src/client/app/bandejaMotor.ts
  - webapp/src/worker/escrituraBandeja.ts
  - webapp/src/worker/lecturas/bandeja.ts
  - webapp/supabase/ (migración nueva)
---
# Paridad app y web: Bandeja: guardar no falla ni duplica (1 de 2)

**Qué gana la persona.** Los pendientes de un pago planificado se guardan, y la web avisa si un gasto ya está antes de guardarlo dos veces.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-bandeja-guardar-sin-fallos-1`: ahí está cada diferencia con su captura.

**Lleva SQL.** Se aplica en staging y producción antes de desplegar.

## Arreglos

### Los pendientes de un pago planificado, o los que Yala unió, no se pueden guardar en la web (BAN-01, alta)

- **En el iPhone:** Se guardan y se descartan como cualquier otro; al guardarlo, el pago planificado queda marcado como hecho.
- **En la web:** Enseña el formulario y el botón «Guardar» activos, pero al tocarlo sale «Este cambio no se puede hacer desde la web.» Tampoco se puede corregir ni descartar, y «Guardar los completos» lo cuenta y luego dice que se quedó fuera.
- **Ejemplo, y prueba de cierre:** Alquiler S/ 1,500 vence hoy y deja su pendiente completo. En la app: «Guardar» y el pago queda hecho. En la web: «Guardar» da error siempre.
- **Arreglo:** En la web y su base: dejar guardar y descartar estos pendientes marcando el pago como hecho. Mientras tanto, enseñarlos como solo lectura y sacarlos del lote.
- **Nota:** Leído en la función de la base que comparten guardar, editar y descartar; no se ejecutó contra una base.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:1803`, `Yala/Services/DraftService.swift:1194`
- **Código Web:** `webapp/src/client/app/bandejaMotor.ts:31`, `webapp/src/worker/escrituraBandeja.ts:149`, `webapp/supabase/web6_01_escritura_personal.sql:513`, `webapp/src/client/i18n/areas/apuntar.ts:44`

### La web guarda un posible duplicado sin preguntar (BAN-02, alta)

- **En el iPhone:** Al guardar pregunta «Posible duplicado» y si quieres guardarlo de todas formas; mira lo que acabas de corregir y también los pagos de Apple Pay y del correo del banco. En el lote los deja fuera.
- **En la web:** Solo enseña «Ya registrado el…» y guarda sin preguntar. Con Apple Pay y correo del banco no avisa nunca, y tampoco vuelve a mirar si cambias monto o cuenta.
- **Ejemplo, y prueba de cierre:** Apuntas a mano Wong S/ 89.90 y luego llega por Apple Pay, completo. La app avisa y no lo guarda en lote. La web lo guarda con «Guardar los completos»: tu gasto pasa de S/ 89.90 a S/ 179.80.
- **Arreglo:** En la web: preguntar antes de guardar si hay uno parecido, con los datos corregidos, y comparar también Apple Pay y correo con los registros que no salieron de esa misma fuente.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:1699`, `Yala/App/Views/Inbox/InboxView.swift:1573`, `Yala/Services/InboxDuplicateCheck.swift:28`, `Yala/Services/InboxDuplicateCheck.swift:89`
- **Código Web:** `webapp/src/client/app/BandejaDetalle.tsx:249`, `webapp/src/client/app/BandejaDetalle.tsx:400`, `webapp/src/worker/lecturas/bandeja.ts:303`, `webapp/src/worker/lecturas/bandeja.ts:320`, `webapp/src/client/app/bandejaMotor.ts:102`

### No se puede recuperar un pendiente descartado en la web (BAN-05, media)

- **En el iPhone:** «Volver a pendientes» en un descartado, uno a uno o varios. Al tocar uno ya guardado abre su registro, y si ese registro se borró, vuelve a pendientes.
- **En la web:** Archivados es solo lectura: ni vuelve a pendientes ni abre el registro guardado.
- **Ejemplo, y prueba de cierre:** Descartas por error un gasto de S/ 200 en la web: solo lo recuperas con el iPhone.
- **Arreglo:** En la web: botón «Volver a pendientes» en los descartados y «Ver registro» en los guardados.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:1452`, `Yala/App/Views/Inbox/InboxView.swift:1687`, `Yala/App/Views/Inbox/InboxBulkActionsSheet.swift:74`
- **Código Web:** `webapp/src/client/app/bandejaMotor.ts:31`, `webapp/src/worker/escrituraBandeja.ts:152`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-821)

- **BAN-01.** Un pendiente de un pago planificado, o unido, se guarda, edita y descarta en la web. Guardar Alquiler crea el registro y deja el pago hecho en la misma transacción; descartarlo salta esa fecha.
- **BAN-02.** Al guardar, la web pregunta si ya hay uno parecido, con los datos corregidos. Compara también Apple Pay y el correo del banco con lo que no salió de esa misma fuente. En el lote quedan fuera y se dice cuántos.
- **BAN-05.** En Archivados: «Volver a pendientes» y «Ver registro». Un guardado cuyo registro se borró vuelve a pendientes.

Necesita `webapp/supabase/web9_01_paridad_bandeja.sql` en staging y producción. Hasta entonces, los pendientes de pago y los unidos se ven solo para leer y quedan fuera del lote. Pruebas: `webapp/test/paridad-bandeja/`.
