---
id: 2026-12-28-web-rediseno-12-reportes-flujo-de-caja
status: done
priority: high
area: web
created: 2026-12-28
updated: 2026-12-29
source: Pieza 12 de 14 del rediseño de app.yala-app.pe aprobado por Jürgen el 28-dic-2026 (tickets/done/maquetas-rediseno-app-web.md). Card YAL-812.
---
# App web: Reportes › Flujo de caja

**Falta para verla con datos:** que Dan aplique `webapp/supabase/web8_04_flujo_lectura.sql` en staging y en producción. Hasta entonces la pestaña dice «Aquí todavía no puedes ver tu flujo de caja». Después se prueba con una cuenta de staging.

**Qué cambia para quien usa la web.** Reportes tiene dos pestañas: Comparativa y Flujo de caja. La nueva dice con cuánto cerrarías el último mes de tu plan, enseña el saldo al cierre de cada mes y abre el mes que toques: con cuánto empieza, qué entra, qué sale y con cuánto cierra. Al lado, cada categoría con lo real y lo que planeaste. Abajo, la tabla mes a mes. Es solo de consulta: el plan se crea y se cambia en el iPhone.

## La decisión

Jürgen, 29-dic-2026: **«Web y la IA»**. La web y el conector de IA pueden leer el plan de flujo de caja de cada persona: solo sus propias filas y sin escritura.

- **SQL sin aplicar**, con su marcha atrás (`web8_04_rollback.sql`). Comparado con el catálogo de staging y de producción en solo lectura: las columnas están y ningún nombre de política choca. Probado en un Postgres local: aplica dos veces, cada persona ve solo lo suyo, escribir da error y la marcha atrás lo deja como estaba.
- **Política de privacidad**, en los 11 idiomas: el plan, sus líneas y los ajustes entran en lo que leen la web (sección 4) y el asistente conectado (sección 8).

## Qué quedó hecho

- **La proyección es la del iPhone.** Se comparó con el código de la app sobre 211 planes de prueba con saldos, promedios, pagos planificados, ventas en cuotas, grupos y varias monedas. Coinciden al céntimo. Uno se descartó: su resultado en la app dependía de la fecha en que corre la prueba, y se rehízo. Seis se quedan en el repo (`mcp/test/golden/flujo-parity.json`): si la app o la web cambian la cuenta, una prueba falla.
- **La pantalla** sigue la versión 2 aprobada, en los 16 idiomas. El mes que miras va en la dirección, y el ojo tapa todos los montos.
- **Con «Solo gastos»** no sale la pestaña, como en la app.

## Distinto de la maqueta

- No está el botón «Ajustar mi plan»: es solo consulta.
- El mes elegido va en tinte suave, no en índigo relleno.
- Si algo movió tu saldo sin ser ingreso ni gasto (una transferencia, un ajuste, el tipo de cambio), sale en su propia línea. Sin ella la suma no cuadraba.

## Lo que no cubre

- **Préstamos con personas:** el iPhone los cuenta en la proyección, pero no los sube a la nube. Quien tenga alguno abierto verá en la web un cierre distinto. La web no puede saber si los hay, así que lo avisa siempre con una línea al pie de la pestaña. Depende de `prestamos-personas-sync-needs-the-loan-columns-on-the-groups-server`.

## Comprobado

Con el arnés local, sin staging: antes y después en claro y oscuro a 1440, 900 y 390 px, con un mes pasado, el actual y uno futuro, con los montos tapados, sin permiso, y en alemán y polaco a 390 px. No se probó con datos reales ni se desplegó.
