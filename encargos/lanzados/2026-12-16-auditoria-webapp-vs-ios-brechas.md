Yala
# Auditoría completa de Yala app web contra la app de iOS: lista priorizada de huecos y lotes para encolar
---
toca: tickets/backlog/2026-12-16-auditoria-webapp-vs-ios-brechas.md, tickets/done/2026-12-16-auditoria-webapp-vs-ios-brechas.md, docs/web-app/auditoria-2026-12-16/
cierre: cierra-sola
esfuerzo: high
card: YAL-526
escrito: 2026-12-16
pruebas-ui: no
---

## Paso 0
*Resuelto el 16-dic de noche, en modo nocturno, sin nadie delante.*

- **Alcance de los lotes:** solo lectura. Registrar y editar desde la web sigue en la 3.0, como dice el plan aprobado.
- **`toca:` solo en `webapp/`:** los cálculos que falten se portan ahí; lo que pide `shared-core/`, gateway o iOS va en «No encolar todavía».
- **Choques:** nadie más toca `webapp/` ni `docs/web-app/`. El lote 1 crea textos y rutas por área para que los demás no choquen.
- **Capturas de iOS:** las que ya estaban en el repo. La web se sirve en local con datos de ejemplo.

Escrito: 2026-12-16 20:15 Lima, en el chat de Frank. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en origin/2.4.

Jürgen lo pidió el 16-dic a las 20:13 (en chat: «veo que yala app web sigue bastante incompleta. Encolemos todo lo pendiente que haya. Antes lanza una sesion que la repase por completo y la compare contra la app y encuentre todos los huecos o pendientes. Que te despierte y te de esa lista y en base a eso encola todo lo necesario […] a dos carriles. NO perdamos la noche.»). card YAL-526, https://linear.app/yala-pe/issue/YAL-526. Unas 2 h. Esta sesión NO construye nada: audita y entrega la lista. Frank encola los lotes apenas lo despiertes.

## Contexto
- Yala app web vive en `webapp/` (Vite + Worker de Cloudflare; `webapp/src/client/app`, `webapp/src/client/i18n`, `webapp/src/worker`, `webapp/supabase`). Lee primero `webapp/README.md` (lotes 0 a 6 y producción), `docs/web-app/index.html` (plan y las 13 decisiones aprobadas), `docs/web-app/parecida-a-la-app/` y `docs/web-app/produccion/`.
- Últimos cambios en origin/2.4: lote 5 «como la app» (Planificación, Estadísticas, Grupos, Bandeja y Ajustes), lote 6 (entrada y QR sobre la bienvenida de la app), logo oficial y tema claro u oscuro, «Debés» en español de Argentina.
- Cards abiertas de la web en Linear (míralas con `tablero ver <card>`): YAL-47 (Lote L16 · Yala web a producción), YAL-37 (probar entrar en producción, en QA), YAL-55, YAL-32, YAL-31, YAL-246, YAL-516. Busca más con `tablero listar --proyecto Yala --buscar web` y `--buscar navegador`.
- La app de referencia es la de iOS en origin/2.4 (`Yala/`), solo para LEER y comparar.
- En paralelo corren el barrido y la subida del build 5 de iOS. Esta sesión es el segundo carril: nunca toca código de iOS.

## Qué se pide
1. Repasar POR COMPLETO la web: cada ruta, vista, componente y flujo; estados vacíos, de carga y de error; entrada, sesión y permisos; Panel, Registros o Movimientos, Bandeja y Apuntar, Planificación y pagos planificados, Presupuestos, Estadísticas y Reportes, Grupos (leer y escribir), Ajustes y Configurar, Yala Pro, Yala IA y la mascota si aplica, búsqueda, exportar, idiomas (los 16), tema claro u oscuro, accesibilidad y diseño adaptable (móvil, tableta, escritorio). Puedes correr la web en local y las pruebas de `webapp/` (vitest) solo para ver qué funciona; abrir el staging (https://yala-web-staging.misty-surf-6866.workers.dev) solo para mirar, sin cuentas reales.
2. Compararla pantalla por pantalla y flujo por flujo contra la app de iOS de origin/2.4: qué hay en iOS y falta en la web, qué está a medias, qué está roto y qué difiere (cifras, textos, formato, orden, iconos).
3. Revisar los PR abiertos (`gh pr list`) y las cards de Linear de la web para separar lo ya hecho o en vuelo de lo que falta de verdad. No dupliques lo que ya está en un PR abierto o en una card con encargo.
4. Entregar:
   - Un artifact visual de Claude con el mapa completo de paridad por pantalla y flujo (hecho / incompleto / falta / roto), con capturas de la web junto a la pantalla equivalente de iOS cuando ayuden.
   - `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md` en el repo, con TODOS los huecos agrupados en lotes listos para encolar esta noche. Por lote: slug en kebab, título humano, impacto para el usuario, alcance exacto, criterios de éxito, `toca:` propuesto de 15 archivos o menos SOLO dentro de `webapp/` (más su ticket), disjunto de iOS y disjunto entre lotes cuando se pueda, unas 1,5 a 2 h cada uno, si necesita despliegue o SQL (eso queda para Dan) y dependencias entre lotes. Ordenados por impacto. Al final, lo que no conviene encolar todavía y por qué.
   - Una copia idéntica en la Mini, en `/Users/jur/Claude/entregas/2026-12-16-auditoria-webapp-vs-ios/brechas-para-encolar.md`. Si estás en la Max, cópiala con `ssh mini 'mkdir -p ~/Claude/entregas/2026-12-16-auditoria-webapp-vs-ios'` y `scp <archivo> mini:Claude/entregas/2026-12-16-auditoria-webapp-vs-ios/brechas-para-encolar.md`, y verifica con `ssh mini 'ls -l ~/Claude/entregas/2026-12-16-auditoria-webapp-vs-ios/'`.
5. Despertar a Frank ANTES de `/cerrar-total`, con el PR ya abierto y la copia en la Mini verificada. Es una orden de Jürgen para esta sesión: el cierre normal no despierta a nadie y `preguntar-bot` en modo nocturno solo guarda la consulta hasta las 05:30, así que NO uses `preguntar-bot`. Corre, desde la carpeta de tu worktree, exactamente:

       python3 ~/.claude/hooks/avisar_grok.py --avisar consulta-bot --texto "Yala · Auditoría web lista: N lotes para encolar ya (los 3 primeros: <slug-1>, <slug-2>, <slug-3>). Lista completa en docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md (rama encargo/2026-12-16-auditoria-webapp-vs-ios-brechas, PR #<n>) y copia en entregas de la Mini, carpeta 2026-12-16-auditoria-webapp-vs-ios. Encólalos en el segundo carril."

   Rutas relativas al repo, no absolutas (el aviso borra las absolutas), y menos de 600 caracteres. Si sale con error, reintenta una sola vez y anótalo en el cierre. No esperes respuesta de Frank: después del aviso, cierra normal. Este aviso no es una pregunta ni un BLOQUEANTE.

## Cómo se sabe que está bien
- Ninguna pantalla o flujo de iOS queda sin fila en el mapa de paridad.
- Cada hueco del mapa está en un lote o en «no encolar todavía» con su motivo.
- Cada lote trae `toca:` de 15 archivos o menos dentro de `webapp/`, criterios de éxito y tamaño de unas 2 h.
- El archivo está en el PR y en la Mini, y Frank recibió el aviso.

## Qué NO hay que tocar
- No escribas código: ni de la web ni de iOS. Solo el ticket y `docs/web-app/auditoria-2026-12-16/`.
- `Yala/`, `YalaTests/`, `YalaUITests/`, `qa/`, `shared-core/`, `gateway/`, `panel/`, `Web/`, `marketing/`: solo lectura.
- Nada de producción, despliegues (Worker, gateway, Supabase), SQL ni App Store Connect.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales en la web; nada de cerrar ni abrir sesiones reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.
- Nunca declares ni toques Yala/, YalaTests/ ni tickets/ enteros.

## Pruebas y dispositivos
Sin simulador ni iPhone: la comparación con iOS se hace leyendo el código de origin/2.4 y las capturas que ya están en el repo (`capturas/`, `docs/`). No compiles la app de iOS.

## Entrega
- Al empezar, crea `tickets/backlog/2026-12-16-auditoria-webapp-vs-ios-brechas.md` (card YAL-526); al cerrar, muévelo a `tickets/done/`.
- PR contra 2.4 con el ticket y `docs/web-app/auditoria-2026-12-16/`, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable (no Markdown ni PDF); el cierre lo enlaza.
- cierra-sola: termina con `/cerrar-total` después del aviso a Frank.
