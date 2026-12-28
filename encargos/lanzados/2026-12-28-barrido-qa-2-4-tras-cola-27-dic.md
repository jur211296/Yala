Yala
# Barrido de calidad de Yala 2.4 después de toda la cola, antes de subir a TestFlight
---
card: YAL-792
escrito: 2026-12-27
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
pruebas-pesadas: si
depende: Yala/encender-canales-tarjeta-correo, Yala/mascota-escondible-borde-derecho, Yala/cifra-grande-elegida-una-vez, Yala/lote-guardado-y-tipo-de-cambio, Yala/ofertas-pro-servidor-firma-y-campanas, Yala/lote-cifras-aproximadas-y-permisos, Yala/ciclo-dia-de-pago-base-y-menu, Yala/ofertas-pro-banda-y-codigo, Yala/lote-pruebas-y-gate-pendientes, Yala/ciclo-dia-de-pago-presupuestos-avisos-informes, Yala/animaciones-resorte-c-panel-y-periodo, Yala/animaciones-resorte-c-guardar-presupuesto-mas, Yala/lote-panel-texto-grande-y-saldo-inicial, Yala/guias-web-al-dia-con-2-4
toca: tickets/done/2026-12-27-barrido-qa-2-4-tras-cola-27-dic.md
---

## Contexto

Escrito el 2026-12-27. Jürgen contestó ese día las decisiones pendientes de 2.4 (t2581u) y ordenó: «Lanza todo con esas decisiones, encólalo y también encóla lo demás que tengas de hallazgos y que tengas listo para lanzar. Armemos una cola larga y al final de todo pongamos un barrido y una subida a test flight» (t2582u).

Esta sesión arranca cuando hayan cerrado todos los encargos de la cola del 27-dic. La siguiente, cierre de 2.4 y subida a TestFlight, espera a que esta cierre.
- Formato: `tickets/done/barrido-2-4-tras-los-tres-lotes.md` y `docs/qa/testflight-2-4-build-9/`.
- Lo nuevo de esta cola: canales de la tarjeta del correo encendidos en el servidor; mascota escondible al borde derecho; cifra grande elegida una vez; mes desde el día de cobro; animaciones expresivas; ofertas de Yala Pro; lotes de cifras aproximadas y permisos, guardado y tipo de cambio, Panel con texto grande, pruebas internas; guías de la web.

## Qué se pide

0. `git fetch` y `gh pr list -R jur211296/Yala --state open --base 2.4`. Si algún PR de esta cola sigue abierto, mira su estado: si está verde sin merge, activa el auto-merge; si está rojo, clasifícalo (falso: re-run; real: arreglo chico en su rama). No esperes a que entre: anota cuáles quedan abiertos para la sesión de cierre. Arma la lista de lo mergeado desde la build 9 y anota el commit exacto que mides.
1. Usa la skill /barrido-qa si existe. Primero Yala Dev (staging) y simulador; después un dispositivo.
2. Recorre lo nuevo desde la build 9 en iPhone chico y grande, claro y oscuro, es-419, en y pt-BR en lo que cambió, y texto grande (XXL). Revisa en especial: la misma cifra grande en Panel, Estadísticas y Tendencias; el ciclo del día de cobro en Panel, Presupuestos, Estadísticas e Informes; la mascota escondida y recuperada; las animaciones con y sin «Reducir movimiento»; la página de Pro sin campaña; las marcas «≈».
3. Regresión corta: entrada, Panel, Registros, Presupuestos, Planificación, Ajustes, Grupos, cuotas, importar y exportar, Bandeja, conciliación, volver del fondo.
4. Suite unitaria completa una sola vez, pruebas de interfaz críticas de lo nuevo (tope 30 min) y `npm test` de `gateway/` y `webapp/` si cambiaron.
5. Ante un fallo grave, mídelo contra la versión publicada y contra la build 9 de 2.4 antes de decidir si bloquea la subida.
6. Solo un arreglo trivial puede entrar en este PR. Los bugs reales van a cards en Backlog (`tablero crear --proyecto Yala --version 2.4 --cierre cierra-sola --agente frank`).
7. Informe en `tickets/done/2026-12-27-barrido-qa-2-4-tras-cola-27-dic.md` con commit medido, PR desde la build 9, PR abiertos, lo probado, hallazgos con severidad y la línea «La subida puede seguir: sí/no, porque…».

## Qué NO hay que tocar

- No subas nada a TestFlight.
- No despliegues gateway, web, conector ni Supabase.
- No toques código productivo salvo un arreglo trivial.
- No toques el borrador #1695 ni `docs/propuestas/postulacion-tienda-chatgpt/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cómo se sabe que está bien

- Informe con el commit medido y la línea «La subida puede seguir: sí/no».
- Artifact visual con capturas frescas.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. No esperes el CI ni el merge de ningún otro PR. Justo antes de abrir tu PR, `git fetch` y un solo rebase sobre `origin/2.4`, y build/simulador una vez después.
- Confirma primero que cada punto sigue vigente en `origin/2.4`; si alguno ya está resuelto, no lo rehagas y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (ni Co-Authored-By de IA); el hook la rechaza.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- **Simuladores:** tienes permiso explícito para usar un segundo simulador si lo necesitas (tope: 2 simuladores en la Max y 1 en la Mini) o el iPhone 14 de QA (UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado: si está ocupado, sigue con otra cosa o con un simulador. En el iPhone 14 solo Debug-Dev con `test@yala-app.pe`; nunca datos reales, producción ni el iPhone personal de Jürgen. Apaga y limpia los simuladores que enciendas.
- Al lanzar y al cerrar, borra sin preguntar el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. El cierre lo enlaza.

## Cierre

Modo `cierra-sola`: con el trabajo completo, termina con `/cerrar-total`, deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Si en modo nocturno surge algo vital, preserva el trabajo con checkpoint recuperable y deja la card en «Espera decisión», sin dar por completo lo incompleto. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en semi, sin consultar: son menores y reversibles.

**D1 · ¿Qué código se mide?** → `origin/2.4` más los dos PR abiertos de la cola, sumados en local.
Por qué: es lo que llevará la build. Descartada: medir solo `2.4` y repetir cuando entraran.

**D2 · ¿Se arregla algún hallazgo aquí?** → No: dos cards en Backlog.
Por qué: los dos son leves y tocan pantallas de la app; un arreglo obligaría a repetir la suite antes de subir.

**D3 · ¿Contra qué se comparan?** → Contra la build 9, compilada aparte. La 2.3.1 solo se leyó.
Por qué: el encargo pide medir contra la publicada un fallo grave, y no hubo ninguno.

**D4 · ¿Con qué datos en el iPhone 14?** → Con datos sembrados en local, sin cuenta.
Por qué: Google pidió la contraseña de la cuenta de pruebas y no se carga la cuenta personal.
