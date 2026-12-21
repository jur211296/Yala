Yala
# Barrido QA completo de 2.4 antes de la build 7, con todo lo que entró desde la build 6
---
toca: tickets/done/barrido-qa-2-4-pre-build7.md
depende: Yala/liveactivity-correo-respeta-silencio-nocturno, Yala/boleta-hoja-linea-selector-y-reparto, Yala/boleta-imagen-compartida-detallada, Yala/arreglo-pr-1628-conflicto-1
cierre: cierra-sola
esfuerzo: high
card: YAL-663
escrito: 2026-12-21
pruebas-ui: si
pruebas-pesadas: si
---

Escrito: 2026-12-21 12:20 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de trabajar.

Jürgen autorizó el 21-dic a las 12:16 (Lima), en el chat de Frank (t2502s13671: «Encolar barrido y subida a TestFlight (build 7)»), encolar al final de la cola dos encargos encadenados: 1) este barrido QA de 2.4 antes de la build 7 y 2) la subida a TestFlight 2.4 build 7 (Yala/subida-testflight-2-4-b7, card YAL-664), que no arranca hasta que este barrido cierre. Este barrido arranca después de las piezas de iOS que seguían en la cola al encolarlo: silencio nocturno de la tarjeta del correo (Yala/liveactivity-correo-respeta-silencio-nocturno), hoja de la línea de la boleta con selector y reparto (Yala/boleta-hoja-linea-selector-y-reparto), imagen compartida detallada de la boleta (Yala/boleta-imagen-compartida-detallada) y el arreglo del conflicto del PR #1628, una sola notificación por gasto (Yala/arreglo-pr-1628-conflicto-1). La pieza del acceso de revisor del conector de ChatGPT (Yala/chatgpt-conector-acceso-revisor-lista) es solo servidor del conector y no entra en esta dependencia. Card de este barrido: YAL-663, https://linear.app/yala-pe/issue/YAL-663/barrido-qa-de-24-antes-de-la-build-7-con-todo-lo-que-entro-desde-la. Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar».

## Contexto
- La última build en TestFlight es Yala 2.4 (6), subida por el PR #1600 (inventario y notas en docs/qa/testflight-2-4-build-6/). El barrido anterior es el de la build 6 (PR #1599, nota tickets/done/barrido-qa-2-4-pre-build6.md): úsalo como formato de referencia, junto con docs/qa/barrido-2-4-build-5/informe.md y tanda.md.
- Desde el merge de #1600 (ef272fe938) entraron a 2.4, entre otros: el gasto compartido repartido que vuelve a la Bandeja (#1603), las piezas 1 a 4 de la mascota (#1604, #1605, #1606, #1608), el lote nocturno de planificados, x100 y curva de ventas (#1607), la auditoría de Live Activities y notificaciones (#1610), las postulaciones a los directorios de Claude y ChatGPT (#1609, #1611, documentos), el paquete de Live Activities y notificaciones (servidor, app, Apple Pay, Bandeja, tarjeta gemela, gateway, canales de iOS 18, cuenta regresiva y texto de la tarjeta unida; #1612 a #1616, #1618, #1623 a #1627 y #1629 a #1634), la propuesta del rediseño de dividir boleta (#1617, documentos), «Tu Yala está listo» (#1619), el paywall iOS rediseñado con la mascota (#1620), los candados Pro de la web con QR y enlace (#1621) y el lote nocturno de splash, Grupos, metas, web y cierre de sesión (#1622). Al arrancar puede haber entrado además lo de las piezas de las que dependes (#1628 y las de boleta) y el acceso de revisor del conector.
- Jürgen eligió para el rediseño de dividir boleta: selector de varias personas, reparto flexible (no siempre en partes iguales) e imagen compartida detallada, porque hay personas que necesitan corroborar al céntimo.

## Qué se pide
0. Paso 0: git fetch. gh pr list -R jur211296/Yala --state open --base 2.4. Si algún PR de 2.4 sigue abierto porque su CI seguía corriendo, mira su estado: si está verde y sin merge, activa o completa el auto-merge; si volvió a rojo, clasifícalo (falso: re-run; real: arreglo chico en su rama) y deja el CI en marcha con auto-merge, sin esperarlo. Si un PR quedó fuera con motivo, anótalo como «no entra en la build 7». Arma la lista de lo mergeado con git log --first-parent --oneline ef272fe938..origin/2.4. Anota el commit exacto que mides.
1. Usa la skill /barrido-qa si existe. Orden: primero lo que se pueda en Yala Dev (staging) y simulador; después lo de un solo dispositivo; al final dos dispositivos.
2. Recorre todo lo nuevo desde la build 6 en iPhone chico y grande, claro y oscuro, es-419, en y pt-BR en lo que cambió, y texto grande (XXL) en lo nuevo:
   - Live Activities y notificaciones: paquete completo de la auditoría (tarjeta del correo del banco, Apple Pay, tarjeta unida y tarjeta gemela, Bandeja que cierra tarjetas, cierre en otros dispositivos, dos pagos o compras iguales, Apple Pay tardío, cuenta regresiva y texto de la tarjeta unida, canales de iOS 18), silencio nocturno de la tarjeta del correo y una sola notificación por gasto con Apple Pay y correo (#1628).
   - Paywall iOS rediseñado con la mascota: animaciones, menos texto y beneficios mostrados de forma visual; compra y restaurar siguen funcionando (sin compras reales).
   - «Tu Yala está listo» al terminar el alta.
   - Mascota: piezas 1 a 4.
   - Lotes nocturnos de arreglos (#1607 y #1622) y gasto compartido repartido que vuelve a la Bandeja (#1603).
   - Rediseño de dividir boleta en iOS: selector de varias personas en la hoja de la línea, reparto flexible con totales que cuadran al céntimo, e imagen compartida detallada, bien escrita y legible.
   - Web: candados Pro con QR y enlace, solo si está desplegada en staging; si no, con sus pruebas.
   - Regresión corta de lo que sigue funcionando: entrada, Panel, Registros, Presupuestos, Planificación, Ajustes, Grupos, cuotas, metas, importar y exportar, volver del fondo.
3. Pruebas automáticas: la suite completa UNA sola vez sobre el commit medido (compilar una vez con build-for-testing y correr con test-without-building), y npm test de webapp/. Una prueba que falla 2 veces por timeout se anota como inestable y se sigue.
4. LECCIÓN FIJA DE BARRIDOS: ante un fallo grave encontrado en el barrido, primero mídelo contra la versión publicada (averigua cuál con asc) y contra la build 6 de 2.4, y registra la evidencia (captura, commit, si viene de antes o entra con qué PR) antes de decidir si entra en un arreglo o bloquea la build 7.
5. Arreglos: solo un arreglo trivial (pocas líneas, sin servidor ni esquema) puede entrar en el PR de esta sesión, con su prueba filtrada. Si hay bugs reales, no los arregles aquí: abre tickets en Backlog (tablero crear --proyecto Yala --version 2.4 --cierre cierra-sola --relacionada-con YAL-663 --agente frank) o repórtalos con severidad.
6. Si hay bloqueantes reales que impidan subir TestFlight build 7, señálalo claramente y márcalo BLOQUEANTE: si debe frenar la subida.
7. Informe en la nota tickets/done/barrido-qa-2-4-pre-build7.md con el commit medido, la lista de PR desde la build 6, lo probado por área, hallazgos con severidad, cards creadas y la línea explícita «La subida puede seguir: sí/no, porque…».

## Seguridad iPhone 14 QA / Yala Dev (obligatoria)
- En el iPhone 14 de QA solo se instala Debug-Dev, nunca un build Debug sobre el Yala de TestFlight. Cuenta de pruebas: test@yala-app.pe en Yala Dev.
- Datos de prueba solo con prefijo «PRUEBA-…» y borrados antes de cerrar (la lista de lo creado y borrado va en el cierre).
- Nunca tocar Shared/grupos ni datos reales. Nunca cerrar sesión ni desinstalar, reinstalar o actualizar TestFlight. Nunca tocar el iPhone personal de Jürgen.
- Esquema de iCloud solo en Development; nada en producción.
- Permiso explícito para un segundo simulador (tope: 2 simuladores en la Max y 1 en la Mini) o el iPhone 14 por DeviceMCP con las reglas de arriba. Si el iPhone 14 está ocupado, sigue con otra cosa.
- Pipeline serial: limpiar, xcodebuild -jobs 2 sin simulador encendido, bootear, pruebas, apagar. Al arrancar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen; apaga y borra los simuladores usados, sin preguntar.

## REGLA DURA · ENTREGABLES VISUALES
- Entrega el informe del barrido QA como artifact visual de Claude (nunca solo Markdown ni PDF), con capturas frescas y verificación visual sin textos superpuestos. El cierre lo enlaza.

## Cómo se sabe que está bien
- Nota tickets/done/barrido-qa-2-4-pre-build7.md con commit medido, lista de PR, hallazgos con severidad y la línea «La subida puede seguir: sí/no».
- Artifact visual de Claude con capturas frescas.
- Cero datos PRUEBA- en cuentas reales al cerrar; simuladores apagados.

## Qué NO hay que tocar
- toca: solo tickets/done/barrido-qa-2-4-pre-build7.md. No toques código productivo salvo un arreglo trivial; cada ampliación puntual va anotada en el cierre.
- No subas nada a TestFlight: eso lo hace la sesión siguiente.
- Producción: no despliegues gateway, web, conector ni Supabase. Los .ckdb sin commitear de ~/Yala no se tocan.
- Gasto: nada fuera del plan de Claude.
- Nunca declares ni toques Yala/, YalaTests/, YalaUITests/, webapp/ ni tickets/ enteros.

## Reglas de la sesión
- Rama base 2.4. Un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con turno_merge.py. Auto-merge sin esperar CI.
- Commits y PR sin firma de IA (el hook de Yala la rechaza).
- Tope de 5 compactaciones: si llegas, cierra lo estable y deja la continuación en una card nueva en «lista para lanzar».
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0

- **Qué se mide:** `origin/2.4` en `b9e964205` más los tres PR abiertos con auto-merge (#1628 `76f7fd0bb`, #1638 `f7053a6fb`, #1639 `907d6929c`), mergeados en local sin conflicto (`349ccd934`, no se sube). Dos de ellos (#1628 y #1638) son dependencias declaradas; #1639 entró después y también va en la build 7 si su CI pasa.
- **#1628 en rojo:** `SaldoPanelConGuardadosSeguidosTests`, prueba con reloj de 8 s que el PR no toca; el mismo PR pasó por la mañana. Clasificado como falso: re-run, sin esperar. La suite local lo confirma o lo desmiente.
- **Ficheros que se tocan:** solo `tickets/done/barrido-qa-2-4-pre-build7.md` y este encargo.
- **Orden:** compilar una vez → unitarias completas una vez → interfaz filtrada a lo nuevo (tope 30 min) → capturas a mano en iPhone chico y grande → web por sus pruebas → iPhone 14 solo si aporta y está libre.
- **Árbol de medida** en `~/Claude/worktrees/`, no en `/tmp`: la lección del barrido anterior.
