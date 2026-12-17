Yala
# Auditoría exhaustiva de Yala app web tras los lotes: verificar que todo se haya implementado bien contra la app de iOS
---
toca: tickets/backlog/2026-12-17-auditoria-webapp-post-lotes-exhaustiva.md, tickets/done/2026-12-17-auditoria-webapp-post-lotes-exhaustiva.md, docs/web-app/auditoria-post-lotes-2026-12-17/
depende: Yala/web-app-salud-financiera, Yala/web-app-flujo-sankey, Yala/web-app-divisas-y-tasas
cierre: cierra-sola
esfuerzo: high
card: YAL-555
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 07:45 Lima, en el chat de Frank. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en origin/2.4.

Jürgen lo pidió el 17-dic a las 07:45 (Lima), en chat: «cuando terminen todas las sesiones de web, lancemos otra auditoria exhaustiva a ver que todo se haya implementado bien como esperamos». card YAL-555, https://linear.app/yala-pe/issue/YAL-555. Unas 2 h. Esta sesión NO construye nada: audita y documenta.

## Contexto
- La auditoría del 16-dic (`docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`, card YAL-526) sacó 23 lotes, que se encolaron en el segundo carril: de `web-app-lo-roto-y-base` a `web-app-divisas-y-tasas` (lo roto y base, direcciones/foco/contraste, registros con filtros y búsqueda, estadísticas por periodos y categorías, cuotas/préstamos/ventas, cuentas con detalle y tarjetas, grupos y personas, pagos con calendario y detalle, presupuestos con detalle, grupos con detalle completo, preferencias de tu app, tendencias y comparación, metas, Bandeja completa, registros con detalle/calendario/Excel, widgets del Panel, Ajustes con cuentas/categorías/Pro, nuevo registro rápido, reportes y comparativa, estadísticas y resumen de grupos, salud financiera, flujo Sankey, divisas y tasas).
- Esta sesión arranca solo cuando cerraron todas esas sesiones (por eso el `depende:`). Que una sesión haya cerrado no garantiza que su PR haya entrado: eso es lo primero que verificas.
- Yala app web vive en `webapp/` (Vite + Worker de Cloudflare). Lee `webapp/README.md` y `docs/web-app/index.html`. La app de referencia es la de iOS en origin/2.4 (`Yala/`), solo para LEER y comparar.
- En paralelo puede estar corriendo trabajo de iOS. Esta sesión nunca toca código de iOS ni de la web.

## Qué se pide
1. Estado en GitHub: `git fetch`; para cada uno de los 23 lotes, busca su PR (`gh pr list -R jur211296/Yala --state all --search "<slug>" --json number,title,state,mergedAt,headRefName,statusCheckRollup`, ramas `encargo/…<slug>`) y confirma si quedó mergeado en origin/2.4, o si quedó abierto, en rojo, en conflicto o incompleto. Revisa también PR abiertos contra 2.4 que toquen `webapp/`.
2. Verificación lote por lote contra `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md` (alcance y criterios de éxito de cada lote) y contra la app de iOS en origin/2.4, pantalla por pantalla y flujo por flujo:
   - funcionalidad completa; navegación y botón Atrás;
   - filtros y búsqueda;
   - estadísticas, reportes, Sankey, divisas y salud financiera (cifras iguales a iOS con los mismos datos de prueba);
   - grupos y personas; metas, cuotas, presupuestos y pagos;
   - Bandeja, Panel, Ajustes y Pro;
   - estados vacíos, de carga y de error;
   - contraste y accesibilidad;
   - traducciones (es, en y es-AR con «Debés»; revisa que no queden claves sin traducir en los demás idiomas);
   - diseño adaptable en móvil y escritorio.
   Puedes correr la web en local para mirar (con datos de prueba, sin cuentas reales) y abrir el staging (https://yala-web-staging.misty-surf-6866.workers.dev) solo para mirar.
3. En `webapp/`: corre el typecheck, la suite de tests (vitest) y `vite build`. Reporta si todo compila y pasa, cuántos tests, y cualquier warning grave o regresión.
4. Entregar:
   - Un artifact visual de Claude con el semáforo completo por lote y por pantalla (Bien / Incompleto / Roto / PR sin mergear) y un veredicto claro: ¿está lista para desplegar a staging? ¿y a producción? Con capturas de la web junto a la pantalla de iOS cuando ayuden.
   - `docs/web-app/auditoria-post-lotes-2026-12-17/veredicto-y-huecos.md` en el repo, con el semáforo, el veredicto y una lista priorizada de ajustes o lotes de pulido que hagan falta. Por lote de pulido: slug en kebab, título humano, impacto para el usuario, alcance exacto, criterios de éxito, `toca:` propuesto de 15 archivos o menos dentro de `webapp/` (más su ticket), unas 1,5 a 2 h, si necesita despliegue o SQL (eso queda para Dan).
   - Una copia idéntica en la Mini, en `/Users/jur/Claude/entregas/2026-12-17-auditoria-webapp-post-lotes/veredicto-y-huecos.md`. Si estás en la Max, cópiala con `ssh mini 'mkdir -p ~/Claude/entregas/2026-12-17-auditoria-webapp-post-lotes'` y `scp <archivo> mini:Claude/entregas/2026-12-17-auditoria-webapp-post-lotes/veredicto-y-huecos.md`, y verifica con `ssh mini 'ls -l ~/Claude/entregas/2026-12-17-auditoria-webapp-post-lotes/'`.
5. Despertar a Frank ANTES de `/cerrar-total`, con el PR ya abierto y la copia en la Mini verificada. No uses `preguntar-bot`. Corre, desde la carpeta de tu worktree, exactamente:

       python3 ~/.claude/hooks/avisar_grok.py --avisar consulta-bot --texto "Yala · Auditoría post-lotes de la web lista: <veredicto en una frase>. Lotes bien: N de 23; incompletos o rotos: M; PR sin mergear: K. Detalle en docs/web-app/auditoria-post-lotes-2026-12-17/veredicto-y-huecos.md (PR #<n>) y copia en entregas de la Mini."

   Rutas relativas al repo, no absolutas, y menos de 600 caracteres. Si sale con error, reintenta una sola vez y anótalo en el cierre. No esperes respuesta: después del aviso, cierra normal.

## Cómo se sabe que está bien
- Los 23 lotes tienen fila en el semáforo con su estado en GitHub y su verificación funcional.
- Ninguna pantalla de la web queda sin fila por pantalla.
- Typecheck, tests y `vite build` corridos y reportados con resultado.
- Veredicto claro de staging y producción, y lista priorizada de ajustes.
- El informe está en el PR y en la Mini, y Frank recibió el aviso.

## Qué NO hay que tocar
- No escribas ni modifiques código: ni de `webapp/` ni de iOS. Solo el ticket y `docs/web-app/auditoria-post-lotes-2026-12-17/`.
- `Yala/`, `YalaTests/`, `YalaUITests/`, `webapp/`, `shared-core/`, `gateway/`, `panel/`, `Web/`, `marketing/`: solo lectura.
- No despliegues el Worker ni nada a producción o staging; nada de SQL, migraciones ni App Store Connect.
- Si un PR de lote quedó abierto o rojo, NO lo arregles ni lo mergees: anótalo en el semáforo y en la lista priorizada.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales en la web. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude. Un menú que pueda gastar dinero no se contesta con la recomendada: se anota y se sigue sin gastar.
- Nunca declares ni toques Yala/, YalaTests/ ni tickets/ enteros.

## Pruebas y dispositivos
Sin simulador ni iPhone: la comparación con iOS se hace leyendo el código de origin/2.4 y las capturas que ya están en el repo. No compiles la app de iOS.

## Entrega
- Al empezar, crea `tickets/backlog/2026-12-17-auditoria-webapp-post-lotes-exhaustiva.md` (card YAL-555); al cerrar, muévelo a `tickets/done/`.
- PR contra 2.4 con el ticket y `docs/web-app/auditoria-post-lotes-2026-12-17/`, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable; el cierre lo enlaza.
- cierra-sola: termina con `/cerrar-total` después del aviso a Frank.

## Paso 0 — decisiones

> Resueltas en semi el 17-dic-2026: todas menores y reversibles. Se anotaron al escribir el informe.

- **Alcance.** Solo se lee código; se escriben el ticket, `docs/web-app/auditoria-post-lotes-2026-12-17/` y este Paso 0.
- **Cómo se mira la web.** El Worker de verdad sobre la nube falsa de `webapp/test/fakes.ts`, con datos inventados.
- **Comparación con iOS.** Cinco revisores de solo lectura, uno por grupo de lotes. Lo grave se comprobó después en el código o en el navegador.
- **Estados.** «Roto»: cifra falsa o algo que no se puede usar. «Incompleto»: falta algo del alcance o una regla de la app que se nota.
- **Producción.** La frenan las cifras que contradicen a la app y lo que no se puede usar en el celular.
