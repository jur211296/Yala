Yala
# Web: que Cuentas, el detalle del registro y el conciliador cuenten las cuotas adelantadas
---
escrito: 2026-12-21
toca: webapp/src/worker/lecturas/cuentas.ts, webapp/src/worker/lecturas/registros.ts, webapp/src/worker/conciliador.ts, webapp/test/cuentas.test.ts, webapp/test/registros-detalle.test.ts, webapp/test/paridad/conciliador.test.ts, webapp/test/lote-web-conciliador-cuentas-grupos/
esfuerzo: medium
cierre: cierra-sola
---

## Contexto
Card de Linear: YAL-615 (escrita el 2026-12-18).
YAL-598 (iPhone) y YAL-606 (web, pantalla Cuotas) ya soportan el adelanto parcial de cuotas usando `installment_prepaid_count`. En la web, `webapp/src/worker/lecturas/cuotas.ts` ya lee la columna (con fallback sin la columna si la nube aún no la tiene) y la pasa a `terminos()`, y `webapp/src/worker/lecturas/tarjeta.ts` ya usa `capitalFacturado`.
Sin embargo, todavía faltan tres lecturas del worker que arman las condiciones de la compra sin `installment_prepaid_count`:
1. `webapp/src/worker/lecturas/cuentas.ts` (estado de cuenta de la tarjeta: «Pagas en el corte» / «En cuotas»).
2. `webapp/src/worker/lecturas/registros.ts` (estado de la compra en el detalle del registro).
3. `webapp/src/worker/conciliador.ts` (cuotas esperadas en el corte).

Resultado hoy para quien usa Yala web: tras adelantar cuotas, la tarjeta en Cuentas sigue mostrando lo adelantado como «En cuotas» en lugar de facturado, el detalle del registro puede mostrar «en curso» para una compra ya liquidada, y el conciliador no refleja las cuotas adelantadas.

## Qué se pide
- Pedir `installment_prepaid_count` en las tres lecturas (`cuentas.ts`, `registros.ts` y `conciliador.ts`), con el mismo fallback sin la columna cuando la nube no la tenga (como en `webapp/src/worker/lecturas/cuotas.ts`), y pasarlo a `terminos()`.
- Verificar que tras adelantar cuotas, Cuentas › tarjeta, el detalle del registro y el conciliador cuadren al céntimo con el iPhone y con la pantalla Cuotas de la web.
- Cubrir los tres caminos con pruebas unitarias/de paridad (incluyendo el caso con adelanto parcial, el caso liquidado por adelanto total y el fallback sin la columna) en `webapp/test/cuentas.test.ts`, `webapp/test/registros-detalle.test.ts` y `webapp/test/paridad/conciliador.test.ts` (o `webapp/test/lote-web-conciliador-cuentas-grupos/`).

## Qué NO hay que tocar
- No tocar código de iOS (`Yala/`, `YalaTests/`, `YalaUITests/`) ni `gateway/`.
- No desplegar nada a producción ni a Cloudflare.
- No cambiar el esquema de base de datos ni migraciones.

## Cómo trabajar (común)
- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. NADA entra en `1.0`.
- Antes de tocar nada, confirma en `origin/2.4` que el problema sigue vigente en los tres archivos.
- Tanda nocturna: nadie contesta preguntas: elige lo recomendado (salvo que algo implique gastar dinero aparte del plan o tocar seguridad/producción, en cuyo caso deja checkpoint y no lo hagas).
- Si hay cambio de lógica de dinero/saldos, pasa por el revisor con checklist antes de abrir el PR.
- Corre `npm test` y `npm run typecheck` en `webapp/` y confirma que pasa limpio en verde.
- Reglas de seguridad (por si aplica en pruebas locales): nunca tocar datos reales ni el iPhone personal; cualquier dato de prueba es local y se limpia al cerrar.
- Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de `~/Yala`. Ninguna espera de más de 3 min sin escribir avance.
- Si la sesión pasa de 5 compactaciones, cierra lo estable con un PR parcial y deja un encargo de continuación en «Lista para lanzar».
- Deja el PR en cola de auto-merge y cierra apenas el PR queda abierto con el CI en marcha: NO esperes a que el CI esté verde ni a que el PR entre, ni esperes a ningún otro PR.

## Cierre
Cierra sola con `/cerrar-total` apenas el PR quede abierto con auto-merge activo y CI en marcha (card YAL-615).
Entrega un artifact visual de Claude al cierre (nunca Markdown ni PDF).
Incluye siempre las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».
