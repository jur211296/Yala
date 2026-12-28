Yala
# Guías de la web al día con la 2.4: videos, capturas y pasos
---
card: YAL-778
escrito: 2026-12-27
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
depende: Yala/lote-panel-texto-grande-y-saldo-inicial
toca: Web/public/guias/, Web/src/content/guides.ts, Web/src/content/featuresNew.ts, Web/src/pages/guias/[slug].astro, docs/web-renovacion-2026-12/video-fuente/captura/, docs/web-renovacion-2026-12/video-fuente/guias/, YalaTests/GuiasWebEnlace/GuiasWebEnlaceTests.swift, tickets/done/2026-12-27-guias-web-al-dia-con-2-4.md
---

## Contexto

Escrito el 2026-12-27. Jürgen contestó ese día las decisiones pendientes de 2.4 (t2581u) y ordenó: «Lanza todo con esas decisiones, encólalo y también encóla lo demás que tengas de hallazgos y que tengas listo para lanzar. Armemos una cola larga y al final de todo pongamos un barrido y una subida a test flight» (t2582u).

Depende de `Yala/lote-panel-texto-grande-y-saldo-inicial`. Si su PR todavía está abierto y necesitas su código, parte de su rama `encargo/2026-12-27-lote-panel-texto-grande-y-saldo-inicial` y rebasa una sola vez sobre `origin/2.4` antes de abrir el tuyo. No esperes su CI ni su merge. Va al final de la construcción para que los videos muestren la 2.4 ya con lo nuevo.

YAL-778: las guías de la web ya se llaman como la app y llevan QR (PR #1718, `tickets/done/web-guias-renombrar-y-qr.md`), pero sus videos y las capturas de los PDF son de la 2.3: enseñan «Avisos del banco» y «Tu IA» sueltos en Ajustes.
- Conecta tu IA dice que «Tu IA» está en Ajustes y ahora está en Integraciones.
- Avisos dice «Ya lo configuré» y en la app es «Listo, a probar».
- La página de la función «Correo del banco» (`Web/src/content/featuresNew.ts`) manda a activar «Correo del banco» en Ajustes.
- Los PDF de Avisos de apps y Apple Pay quedaron solo con texto porque sus capturas eran de la 2.3.
- El despliegue de `Web/` sale junto con la 2.4 y lo hace Dan.

## Qué se pide

1. Revisa las seis guías (Apple Pay, Avisos de apps, Conecta tu IA, Correos, Dividir una boleta y La Bandeja) contra la app 2.4 y corrige cada paso o nombre que no coincida, también en las páginas de funciones.
2. Regraba los videos y capturas con la app 2.4 en el simulador, usando los guiones de `docs/web-renovacion-2026-12/video-fuente/captura/`, en claro y oscuro.
3. Regenera los PDF con `docs/web-renovacion-2026-12/video-fuente/guias/pdf.py`, con capturas de la 2.4.
4. Mantén la correspondencia `appSteps` del QR con los pasos de la app.
5. Nota en `tickets/done/2026-12-27-guias-web-al-dia-con-2-4.md` recordando que el despliegue de `Web/` sale junto con la 2.4.

## Diseño

- **Mobbin (regla de Jürgen del 17-dic):** antes de construir la interfaz, busca en Mobbin cómo resuelven otras apps este mismo patrón y cita de 2 a 4 referencias concretas (app y qué tomas de cada una) en el artifact de cierre.
- Antes de diseñar, mira `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas).
- Textos nuevos en español neutro latinoamericano y en los 16 idiomas, en su propio bloque. El catálogo de textos (`Yala/Resources`) no se reserva.

## Qué NO hay que tocar

- No despliegues `Web/`.
- No cambies la app ni las direcciones de las guías.
- No toques `marketing/`.
- No toques el borrador #1695 ni `docs/propuestas/postulacion-tienda-chatgpt/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cómo se sabe que está bien

- `npm run build` de `Web/` en verde y `YalaTests/GuiasWebEnlace/` en verde.
- Videos, PDF y pasos coinciden con la app 2.4; el artifact muestra antes y después.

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
