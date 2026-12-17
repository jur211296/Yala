---
id: 2026-12-16-web-app-preferencias-de-tu-app
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-17-web-app-preferencias-de-tu-app (lote 11 de 23 de la auditoría de Yala web contra la app, YAL-538)
---
# Yala web: respeta cómo tienes configurada tu app

Undécimo de los 23 lotes de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. La web pintaba siempre dos
decimales y el símbolo, el Panel en su orden fijo, con ingresos aunque la app esté en «Solo gastos», y un avatar genérico.

## Qué se pide

- `/api/preferencias` con lo que ya sincroniza la app (`PrefSyncKey`).
- Importes con los decimales y el formato elegidos, y miles desde cuatro cifras en todos los idiomas.
- Panel con las secciones en el orden de la app y sin las ocultas.
- «Solo gastos»: sin ingresos ni «Te queda»; el Panel abre con lo gastado.
- Avatar y tarjeta de perfil de la app en la barra y en Ajustes.
- Solo lectura: en Ajustes se dice que se cambian en el iPhone.

## Paso 0

En el encargo (`encargos/lanzados/2026-12-17-web-app-preferencias-de-tu-app.md`), sección «Paso 0».

## Qué se hizo

- **`/api/preferencias`** (`webapp/src/worker/lecturas/preferencias.ts`) lee de `user_preferences` las claves que
  sincroniza la app (`PrefSyncKey`) con el texto de `PrefValueCodec`. Lo que no entiende cae al valor de fábrica; si la
  lectura falla, contesta igual con los de fábrica y `incompleto`. La web espera a esa respuesta antes de pintar.
- **Importes** con los decimales (0, 1 o 2) y el formato (símbolo o código) elegidos, en toda la web. Miles desde cuatro
  cifras en los 16 idiomas (`useGrouping: "always"`, como el `NumberFormatter` de la app): «1.000» también en español de
  España y en polaco. Lo que se pinta como cero no lleva «−». El CSV sigue con dos decimales.
- **Panel**: sin las secciones ocultas («Tus finanzas» incluida) y el resto en el orden de la app; las tarjetas de
  Planificación en su orden, y Planificación fuera si no le queda ninguna. En escritorio «Últimos registros» sigue a la
  izquierda; en una columna cada sección va en su puesto. Sin preferencias guardadas, el orden de siempre.
- **«Solo gastos»**: el Panel abre con «Gastos de <mes>» (sin saldo, «Tu dinero hoy» ni entradas) y quita los ingresos de
  «Últimos registros»; Registros pide solo gastos (lista, resumen y CSV); Estadísticas pone lo gastado como cifra, quita
  la barra de entradas de Tendencias y fija Distribución en gastos.
- **«Comparar con el período anterior»** apagado: Estadísticas no enseña variaciones.
- **Período por defecto** de la app al entrar en Registros y Estadísticas. El primer día de la semana ya lo respetaba el
  servidor (`calendarioDe`).
- **Avatar** en la barra y en Ajustes (símbolo, emoji o iniciales, en su color) y **tarjeta de perfil** en Ajustes con su
  plantilla (el degradado) o «Tu color», con el texto que mejor se lee. Nueva sección «Personalización» de solo lectura
  con la nota de que se cambia en el iPhone.
- Textos en `webapp/src/client/i18n/areas/preferencias.ts`, 16 idiomas, con el vocabulario de los `.lproj`.

## Cómo se comprobó

- `npm run typecheck`, `npm test` (799, 20 nuevas en `test/preferencias.test.ts`) y `npx vite build`, en verde.
- Las pruebas fijan: los valores de fábrica sin filas; el texto de cada clave y las caídas; la ruta con un lector que
  falla; ningún decimal con `decimales = 0` en los 16 idiomas y cuatro divisas, y el CSV con dos; el código de divisa;
  los miles en es-ES y pl; el cero sin signo; el orden y las ocultas del Panel; el período; las reglas de estilo; las
  iniciales, las caídas del avatar y el contraste de la tarjeta; y el mes en minúscula de «Gastos de diciembre».
- Servidor de ejemplo con tres juegos (sin preferencias, configurado y «Solo gastos»): Panel, Registros, Estadísticas y
  Ajustes en claro y oscuro a 390, 820 y 1280 px. Sin preferencias, el Panel sale idéntico al de antes.

## Quedó fuera

- **Pagos planificados y la Búsqueda** en «Solo gastos»: siguen enseñando ingresos; sus pantallas no estaban en el toca.
- **Íconos de color y monedas secundarias**: se leen y se enseñan en Ajustes, pero aún no cambian las filas.
- **Los dibujos de las plantillas** de tarjeta: solo el degradado.
- **«Últimos registros» en «Solo gastos»** filtra los seis que manda el servidor: con ingresos recientes puede enseñar
  menos de seis.
- **Registros sueltos**: la app los deja con dos decimales (`forceFullPrecision`); la web, por el criterio del encargo
  («ninguna pantalla enseña decimales»), aplica también ahí los decimales elegidos.
