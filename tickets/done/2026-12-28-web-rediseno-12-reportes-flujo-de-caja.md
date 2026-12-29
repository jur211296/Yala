---
id: 2026-12-28-web-rediseno-12-reportes-flujo-de-caja
status: blocked
priority: high
area: web
created: 2026-12-28
updated: 2026-12-28
source: Pieza 12 de 14 del rediseño de app.yala-app.pe aprobado por Jürgen el 28-dic-2026 (tickets/done/maquetas-rediseno-app-web.md). Card YAL-812.
---
# App web: Reportes › Flujo de caja

**Espera una decisión de Jürgen:** si la web puede leer el plan de flujo de caja. Todo lo demás está hecho. Sin ese permiso, la pestaña dice «Aquí todavía no puedes ver tu flujo de caja».

**Qué cambia para quien usa la web.** Reportes tiene dos pestañas: Comparativa y Flujo de caja. La nueva dice con cuánto cerrarías el último mes de tu plan, enseña el saldo al cierre de cada mes y abre el mes que toques: con cuánto empieza, qué entra, qué sale y con cuánto cierra. Al lado, cada categoría con lo real y lo que planeaste. Abajo, la tabla mes a mes. Es solo de consulta: el plan se crea y se cambia en el iPhone.

## La decisión

La web lee la nube con un rol de solo lectura. Ese rol no puede leer `cashflow_plans`, `cashflow_lines` ni `cashflow_overrides` (medido el 28-dic-2026 en producción y en staging). No se amplió nada.

- **Darle la lectura de sus propias filas** (recomendado): el mismo permiso que ya tiene para las metas de ahorro (`webapp/supabase/web4_01_metas_lectura.sql`), en tres tablas y sin escritura. El conector de IA usa el mismo rol, así que también podría leerlas si algún día se le añade una herramienta para eso.
- **No darla:** la pestaña no se publica, o se publica con el aviso.

Con el sí: escribir ese SQL con su marcha atrás, que Dan lo aplique en staging y en producción, probar la pestaña con una cuenta de staging y mergear.

## Qué quedó hecho

- **La proyección es la del iPhone.** Se comparó con el código de la app sobre 211 planes de prueba con saldos, promedios, pagos planificados, ventas en cuotas, grupos y varias monedas. Coinciden al céntimo. Uno se descartó: su resultado en la app dependía de la fecha en que corre la prueba, y se rehízo. Seis se quedan en el repo (`mcp/test/golden/flujo-parity.json`): si la app o la web cambian la cuenta, una prueba falla.
- **La pantalla** sigue la versión 2 aprobada, en los 16 idiomas. El mes que miras va en la dirección, y el ojo tapa todos los montos.
- **Con «Solo gastos»** no sale la pestaña, como en la app.

## Distinto de la maqueta

- No está el botón «Ajustar mi plan»: es solo consulta.
- El mes elegido va en tinte suave, no en índigo relleno.
- Si algo movió tu saldo sin ser ingreso ni gasto (una transferencia, un ajuste, el tipo de cambio), sale en su propia línea. Sin ella la suma no cuadraba.

## Lo que no cubre

- **Préstamos con personas:** el iPhone los cuenta en la proyección, pero no los sube a la nube. Quien tenga alguno abierto verá en la web un cierre distinto. Depende de `prestamos-personas-sync-needs-the-loan-columns-on-the-groups-server`.

## Comprobado

Con el arnés local, sin staging: antes y después en claro y oscuro a 1440, 900 y 390 px, con un mes pasado, el actual y uno futuro, con los montos tapados, sin permiso, y en alemán y polaco a 390 px. No se probó con datos reales ni se desplegó.
