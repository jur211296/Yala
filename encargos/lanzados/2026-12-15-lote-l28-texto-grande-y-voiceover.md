Yala
# Lote L28 · Texto grande y VoiceOver: importes que se cortan, botones fuera de pantalla, iPhone SE y cifras que VoiceOver no lee
---
toca: Yala/App/Views/Shared/AdaptiveRowStack.swift, Yala/App/Views/Shared/AmountText.swift, Yala/App/Views/Statistics/, Yala/App/Tips/CoachMarkOverlay.swift, Yala/App/Views/Voice/, YalaTests/LoteL28TextoGrande/, YalaUITests/LoteL28TextoGrande/, tickets/backlog/2026-12-15-lote-l28-texto-grande-y-voiceover.md, tickets/done/2026-12-15-lote-l28-texto-grande-y-voiceover.md
cierre: cierra-sola
esfuerzo: high
card: YAL-116
escrito: 2026-12-15
pruebas-ui: si
---

Escrito el 15-dic 2026 (Lima), en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó encolarlo el 15-dic a las 16:16 (en chat: «mete un barrido, luego un testflight y luego encola todos los lotes ya armados y todos los bugs sueltos medios»). Es el lote L28 del roadmap de 2.4 (puesto 42). card YAL-116, https://linear.app/yala-pe/issue/YAL-116. Unas 2 h.

## Contexto
Cinco cards pendientes: YAL-66 (con el texto muy grande, importes y rótulos aún se cortan en pantallas secundarias), YAL-79 (con el texto muy grande, la hoja de «datos viejos en tu iCloud» deja sus botones fuera de la pantalla), YAL-82 (con VoiceOver, controles que muestran un importe solo leen su nombre y no la cifra), YAL-83 (en el iPhone SE con texto grande quedan textos cortados, dos pantallas de éxito sin medir y una tarjeta de la guía que puede salirse) y YAL-103 (en el iPhone SE, la hoja de voz a media altura deja «Cancelar» y «Listo» a medias). Lee cada card con `tablero ver <card>` y su ticket si lo nombra (YAL-66, YAL-79, YAL-82, YAL-83, YAL-103), y mide primero en origin/2.4 que el problema siga: si una ya no pasa, no la toques y dilo en el cierre con la evidencia.

Revisado el 15-dic: la sexta card del lote, YAL-86 (la fila de entradas y salidas del hero de Estadísticas cortada con texto grande), ya está hecha y queda fuera.

## Qué se pide
1. Arreglar las cinco con los componentes que ya existen (`AdaptiveRowStack`, `AmountText`) en vez de parches por pantalla: si el arreglo de un componente compartido resuelve varias pantallas, mejor.
2. Lo que no entra en pantalla se apila o se desplaza; nunca se recorta un importe. Los botones de las hojas siempre alcanzables con texto XXL y AX5.
3. VoiceOver lee la cifra con su divisa en cada control con importe que encuentres (la lista de pantallas, en el cierre).
4. Si una pantalla del arreglo vive fuera del toca (por ejemplo la hoja de «datos viejos en tu iCloud»), cambio puntual y anotado.

## Cómo se sabe que está bien
- Capturas reales de antes y después en iPhone SE y en un iPhone grande con texto XXL y AX5, para cada card.
- Prueba de accesibilidad (etiquetas con la cifra) en `YalaTests/LoteL28TextoGrande/` y, si hace falta, un flujo en `YalaUITests/LoteL28TextoGrande/`; en verde.
- Cada card cerrada con `Part of` en el PR.

## Qué NO hay que tocar
- Sin rediseñar pantallas: el diseño se mantiene y solo cambia cómo se adapta. No toques la Bandeja (otras sesiones).
- Datos reales de Jürgen: no se tocan. Nada en el esquema de iCloud de producción (el esquema va solo a Development; un despliegue a producción solo lo hace Dan con autorización).
- iPhone 14 de QA (cuenta real de Jürgen con TestFlight): no modificar datos existentes; datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar (la lista de lo creado y borrado va en el cierre); nada en Compartido ni en grupos; no cerrar sesión, no forzar restaurar, no desinstalar, reinstalar ni actualizar TestFlight; no conectar ni desconectar integraciones reales; ningún pago real.
- Nunca instales un build Debug sobre el Yala de TestFlight del iPhone 14: solo Debug-Dev. Nunca el iPhone 18 Pro Max personal de Jürgen.
- Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Nada de producción, App Store Connect, despliegues de gateway, web o Supabase: si algo necesita despliegue, queda anotado para Dan en el cierre.
- Nunca declares ni toques Yala/, YalaTests/, YalaUITests/ ni tickets/ enteros. Fuera del toca solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.

## Pruebas y dispositivos
- Compila UNA vez con `xcodebuild build-for-testing -jobs 2` (simulador por su id, no el genérico, y `-derivedDataPath` propio) sin simulador encendido; después enciende, corre cada prueba filtrada con `test-without-building -only-testing:…` y apaga. Recompila solo si cambia el código. Si `qa/scripts/pruebas-rapidas.sh` está en la base, es la forma normal. La suite completa, una sola vez antes del PR.
- Permiso explícito para un segundo simulador (tope 2 en la Max, 1 en la Mini) o para el iPhone 14 de QA por DeviceMCP, solo con Debug-Dev y con las reglas de arriba. Si el iPhone 14 está ocupado (candado: `python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador; no reintentes en bucle.
- Simulador de iPhone SE (3.ª generación) y uno grande, con texto XXL y AX5, en la misma compilación.
- Al arrancar y al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.

## Entrega
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con el antes y el después de cada card con texto grande y en el iPhone SE, más la lista de controles que VoiceOver ahora lee con su cifra. El cierre lo enlaza.
- Al empezar, crea `tickets/backlog/2026-12-15-lote-l28-texto-grande-y-voiceover.md` (card YAL-116, https://linear.app/yala-pe/issue/YAL-116); al cerrar, pásalo a `tickets/done/2026-12-15-lote-l28-texto-grande-y-voiceover.md` con su nota (qué se hizo, capturas, «Decidido sin consultar»).
- En el cuerpo del PR, `Part of` con cada card que cierre.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción más robusta y lo anotas. Ninguna sesión inventa diseño: lo que no esté decidido queda como propuesta en el artifact y en «Decidido sin consultar».
- Si algo de este encargo contradice un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- Haz un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Termina con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Qué entra de YAL-66, que tiene 15 puntos?** → Lo que corta un importe o un rótulo y se arregla con `AdaptiveRowStack` o `AmountText`. Cada punto se mide antes.
Por qué: el encargo pide componentes compartidos y no rediseñar. Alternativa descartada: los 15 puntos; varios piden diseño (tutorial, Duo, hoja Pro del iPad) y salen a ticket.

**D2 · ¿Cómo no recortar nunca un importe?** → `AmountText` se encoge más solo con texto de accesibilidad; a tamaño normal queda igual.
Por qué: un cambio llega a todas las pantallas. Alternativa descartada: pantalla por pantalla.

**D3 · Botones de las hojas (YAL-79, YAL-103)** → el contenido se desplaza y los botones van fijos abajo en `.safeAreaBar`.
Por qué: es la regla de `swiftui-ds.md` y el siguiente paso escrito en YAL-103. Alternativa descartada: abrir la hoja en grande, que cambia el diseño.

**D4 · Tarjeta de la guía (YAL-83)** → se mide su alto y se acota dentro del área segura; si no cabe, su texto se desplaza y los botones quedan a la vista. A tamaño normal, la distancia de siempre salvo que se saliera.

**D5 · VoiceOver (YAL-82)** → barrido de todo `accessibilityLabel` que tapa un importe, arreglo con `accessibilityValue` y una prueba que falla si vuelve a pasar.

**D6 · Capturas** → una prueba de interfaz que se queda en el repo y se salta sin carpeta de capturas; misma prueba antes y después, XXL y AX5 en el mismo arranque.
