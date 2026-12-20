# Plugin de Yala para Claude

Este plugin conecta Claude con tu cuenta de Yala en la nube para que puedas preguntarle por tus finanzas:
cuánto llevas gastado este mes, cómo vas con tus presupuestos o qué pagas cada mes en suscripciones. Si al
conectar aceptas el permiso de Bandeja, Claude también puede apuntar un gasto o un ingreso como **borrador** en
tu Bandeja: no cuenta en tus saldos ni en tus presupuestos hasta que lo confirmas en la app. Claude no cambia ni
borra nada, y puedes quitarle el acceso cuando quieras.

**Estado: conector de producción.** Apunta a `https://mcp.yala-app.pe/mcp` y se entra con la misma cuenta de la
app (Apple o Google). La postulación al directorio de conectores de Claude **todavía no se ha enviado**: el
material está en `docs/propuestas/postulacion-directorio-claude/` y el envío lo hace Jürgen.

## Qué trae

- `.mcp.json`: el conector MCP remoto de Yala (las herramientas de lectura y, con permiso de Bandeja, `ver_bandeja` y `apuntar_movimiento`, que solo deja borradores en la Bandeja; la lista exacta la fija `mcp/test/toolNames.ts` a partir del código).
- `skills/gasto-del-mes`: cuánto has gastado y en qué.
- `skills/presupuesto`: qué presupuestos van en riesgo y cuánto te queda.
- `skills/recurrentes-a-revisar`: tu gasto fijo mensual y anual, y qué pagos conviene revisar.

## Requisitos

Una cuenta de Yala en modo nube. Si usas Yala en modo privado (iCloud), tus datos no están en la nube y el
conector no ve nada.

## Ejemplos

- «¿Cuánto llevo gastado este mes y en qué?»
- «¿Cómo voy con mis presupuestos?»
- «¿Qué pago cada mes en suscripciones y cuáles debería revisar?»
- «Apunta 25 soles de almuerzo»

## Enlaces

- Cómo conectar tu IA: https://yala-app.pe/funciones/tu-ia/
- Privacy (política de privacidad, sección «Tu IA»): https://yala-app.pe/privacy
- Términos: https://yala-app.pe/terms
- Soporte: https://yala-app.pe/support/ · admin@yala-app.pe
