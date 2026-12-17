---
id: 2026-12-17-web-app-pulido-bandeja-y-cierres
status: done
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

## Qué se hizo

- Cerrar Exportar, Nuevo registro, un gasto o un pago antes de que termine ya no te saca de la pantalla: la web sigue donde estás.
- La Bandeja enseña la moneda, la cuenta y el ícono de cada pendiente («−$ 24.90» para una cuenta en dólares).
- Atrás y Esc vuelven del detalle a la lista. Sin fecha, el detalle solo dice «Falta: Fecha».
- `web5_01` da el permiso de `yala_web_fuentes_unidas` a `yala_mcp_reader` y aborta si no queda puesto. La marcha atrás lo quita.

Comprobado: 18 pruebas nuevas (16 fallan con el código anterior), `typecheck`, `npm test` y `vite build` en verde; el recorrido en
Chromium con el Worker real sobre la nube falsa, antes y después; y el SQL en un Postgres en memoria, dos veces, con su marcha atrás.
Capturas y vídeos: https://claude.ai/artifact/FZTqKPSQkYawaveFM2MZxJ

## Falta para verlo publicado (Dan)

Desplegar el Worker a staging y aplicar `web5_01_bandeja_columnas.sql` corregido en staging y luego en producción. Hasta aplicar el
SQL, la web no sabe la cuenta de un pendiente y la Bandeja sale como antes.

## Encontrado, no tocado

Si cierras la hoja de un gasto o un pago mientras se envía y el envío falla, nadie te avisa: el error vivía en la hoja cerrada.
