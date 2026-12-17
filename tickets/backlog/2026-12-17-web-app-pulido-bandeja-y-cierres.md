---
id: 2026-12-17-web-app-pulido-bandeja-y-cierres
status: in-progress
priority: high
area: web
created: 2026-12-17
updated: 2026-12-17
source: encargo 2026-12-17-web-app-pulido-bandeja-y-cierres (lote de pulido 2 de 8 de la auditoría de Yala web, YAL-559)
---
# Yala web: la Bandeja con su moneda, y cerrar una hoja no te saca de donde estás

Lote de pulido 2 de `docs/web-app/auditoria-post-lotes-2026-12-17/veredicto-y-huecos.md`. Frena producción.

## Qué se pide

- `web5_01`: el rol de la web puede ejecutar la función de «Unido con…», y el SQL aborta si no puede.
- Un cierre que llega tarde (exportar, enviar, gasto, pago) solo cierra su propia hoja.
- Bandeja: moneda, cuenta e ícono por la cuenta y la subcategoría del pendiente, como `InboxDraft.swift`.
- Bandeja: Atrás y Esc vuelven del detalle a la lista. Sin fecha, no se enseña la de llegada como «Fecha».

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

1. Cada hoja abierta lleva una marca propia en el historial (`clave`). Lo que tarda cierra con `nav().cerrarSuya(capa)`:
   si esa hoja es la de arriba, vuelve atrás; si ya no está, no hace nada; si tiene otra encima (la búsqueda), la de
   encima se queda y la suya no vuelve a salir al volver.
2. Moneda de un pendiente: la de su cuenta, la guardada o, si no tiene ninguna, tu divisa principal (lo mismo que
   `InboxDraftDisplayCurrencyLogic`). De un archivado: primero la guardada.
3. Un gasto de grupo sin cuenta ni moneda guardada sale sin símbolo: la app lee la divisa del gasto del grupo y la web no
   tiene ese enlace. Ponerle tu divisa principal podría ser falso.
4. Sin el permiso de `web5_01` la web no sabe la cuenta: la Bandeja sale como hoy, sin adivinar la moneda.
5. Color del ícono: el de la categoría, como la app.
6. La ✕ cierra la Bandeja entera aunque haya un detalle abierto; Esc, Atrás y tocar fuera vuelven a la lista.
7. El detalle se guarda en el historial por su identificador; ni importes ni textos.
