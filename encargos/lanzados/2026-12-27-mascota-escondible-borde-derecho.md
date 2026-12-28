Yala
# Poder esconder la mascota flotante empujándola al borde derecho
---
card: YAL-771
escrito: 2026-12-27
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
toca: Yala/App/Views/Shared/GotaVivaSobreElMas.swift, Yala/App/Views/Shared/BotonMas.swift, Yala/App/Views/Shared/MascotaEscondible/, YalaTests/MascotaEscondible/, YalaUITests/MascotaEscondible/, tickets/done/2026-12-27-mascota-escondible-borde-derecho.md
---

## Contexto

Escrito el 2026-12-27. Jürgen contestó ese día las decisiones pendientes de 2.4 (t2581u) y ordenó: «Lanza todo con esas decisiones, encólalo y también encóla lo demás que tengas de hallazgos y que tengas listo para lanzar. Armemos una cola larga y al final de todo pongamos un barrido y una subida a test flight» (t2582u).

Sobre la mascota que flota encima del «+» (YAL-771), Jürgen decidió (t2581u-2): «La dejamos como está ahorita. Estaba pensando si se podía esconder al empujarla al borde derecho, quizá asomándose o algo así, no se, por si el usuario quiere esconderla y que se mantenga persistente la preferencia».
- La mascota se queda donde está hoy, encima del «+». **No** se mueve a la barra de arriba ni a ninguna de las otras posiciones de la maqueta.
- Hoy vive en `Yala/App/Views/Shared/GotaVivaSobreElMas.swift` y la monta `Yala/App/Views/Shared/BotonMas.swift`. Tocarla abre Yala IA (o la mejora de Pro si tiene candado). Su zona de toque no pisa la del «+».
- Antecedente: `tickets/done/maquetas-posicion-mascota-flotante.md`. La maqueta (parche y capturas) está en la Max, en `~/Claude/entregas/2026-12-25-maquetas-posicion-mascota-flotante/`. Si corres en la otra máquina, léela por `ssh max` o cópiala a tu carpeta temporal. Es solo referencia: no subas el parche de la maqueta.

## Qué se pide

1. Mantén la posición flotante actual como estado normal y de fábrica.
2. Gesto para esconderla: empujar o deslizar la mascota hacia el borde derecho de la pantalla. Queda recogida en ese borde, a la misma altura, asomándose como una pestaña discreta que deja ver que está ahí sin tapar contenido.
3. Recuperarla: tocar la pestaña o arrastrarla de vuelta hacia la izquierda la devuelve a su sitio encima del «+». Tocar la pestaña solo la recupera; no abre Yala IA en ese mismo toque. Una vez visible, tocarla abre Yala IA como hoy.
4. La preferencia es persistente: se guarda en el teléfono y se respeta al cambiar de pantalla y al cerrar y volver a abrir la app. Vale igual en todas las pantallas donde sale la mascota (Panel, Registros, Compartido, Estadísticas). Usa `@AppStorage` o un almacén propio en `Yala/App/Views/Shared/MascotaEscondible/`, sin tocar `AppPreferences`.
5. El arrastre no debe abrir Yala IA por accidente ni interferir con el toque o la pulsación larga del «+», ni con el desplazamiento de la página.
6. Accesibilidad: acción de VoiceOver para esconder y mostrar; con «Reducir movimiento», el cambio va sin animación elástica.
7. Pruebas en `YalaTests/MascotaEscondible/` (umbral del gesto, persistencia) y una prueba de interfaz corta en `YalaUITests/MascotaEscondible/`. Capturas en iPhone SE y grande, claro y oscuro, con la mascota visible y escondida.
8. Nota en `tickets/done/2026-12-27-mascota-escondible-borde-derecho.md`.

## Diseño

- **Mobbin (regla de Jürgen del 17-dic):** antes de construir la interfaz, busca en Mobbin cómo resuelven otras apps este mismo patrón y cita de 2 a 4 referencias concretas (app y qué tomas de cada una) en el artifact de cierre.
- Antes de diseñar, mira `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas).
- Textos nuevos en español neutro latinoamericano y en los 16 idiomas, en su propio bloque. El catálogo de textos (`Yala/Resources`) no se reserva.

## Qué NO hay que tocar

- No cambies la posición de la mascota cuando está visible ni el aspecto del «+».
- No quites el acceso a Yala IA desde el «+».
- No toques `gateway/`, `webapp/` ni `Web/`.
- No toques el borrador #1695 ni `docs/propuestas/postulacion-tienda-chatgpt/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cómo se sabe que está bien

- Empujar la mascota al borde derecho la deja asomada como pestaña; tocarla o arrastrarla la devuelve.
- Tras cerrar y abrir la app, sigue como la dejó la persona.
- El toque normal sigue abriendo Yala IA y el «+» funciona igual.
- Pruebas de `YalaTests/MascotaEscondible/` y `YalaUITests/MascotaEscondible/` en verde y capturas en el artifact.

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

> Resueltas en autónomo (semi): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí. Por qué: una pieza nueva y tres líneas en `BotonMas`. Descartado: partirlo.

**D2 · ¿Cuánto hay que empujarla?** → 32 pt hacia la derecha, o un gesto rápido más corto; más horizontal que vertical.
Por qué: tiene 23 pt hasta el borde, así que 32 no sale por accidente. Descartado: soltarla pegada al borde, que obliga a llegar justo.

**D3 · ¿Qué se ve escondida?** → Media Gota quieta en una pestaña de 26 pt pegada al borde; se toca en 44 pt.
Por qué: 26 pt no llega a donde empiezan los importes. Descartado: una flecha sin mascota, que no dice qué hay ahí.

**D4 · ¿Dónde se guarda?** → `@AppStorage` propio, y «Vaciar mis datos» la devuelve a su sitio como a las demás preferencias de la mascota.
Por qué: ese borrado es también el que limpia entre pruebas de interfaz. Pide una línea en `DataWipeService` y otra en su prueba,
fuera del `toca:`; ninguna sesión ni PR las toca. También `GotaQueHablaTests`, que fijaba quién monta la Gota. Descartado: dejarla fuera, y que quedara escondida para otra persona u otra prueba.

**D5 · ¿Cambia el margen del final de cada página al esconderla?** → No.
Por qué: la pestaña sigue a esa altura y el contenido saltaría al esconderla. Descartado: recuperar esos 64 pt.
