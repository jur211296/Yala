Yala
# Lote P15 · Yala Pro: «Volver a Pro» para quien ya estuvo y la comparación de ofertas con RevenueCat
---
toca: Yala/App/Views/Subscription/, Yala/App/Logic/ProPlanStatusLogic.swift, Yala/Utils/L10n+VolverAPro.swift, Yala/Resources/*.lproj/VolverAPro.strings, YalaTests/VolverAPro/, docs/propuestas/ofertas-pro-revenuecat/, tickets/backlog/2026-12-15-lote-p15-pro-volver-a-pro-y-ofertas.md, tickets/done/2026-12-15-lote-p15-pro-volver-a-pro-y-ofertas.md
cierre: cierra-sola
esfuerzo: medium
card: YAL-111
escrito: 2026-12-15
pruebas-ui: si
---

Escrito el 15-dic 2026 (Lima), en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó encolarlo el 15-dic a las 16:16 (en chat: «mete un barrido, luego un testflight y luego encola todos los lotes ya armados y todos los bugs sueltos medios»). Es el lote P15 del roadmap de 2.4 (puesto 35). card YAL-111, https://linear.app/yala-pe/issue/YAL-111. Unas 2 h.

## Contexto
Tres cards: YAL-41 (Yala Pro recuerda a quien ya estuvo: «Volver a Pro» en vez de «Suscribirse», en la página de Pro y en los momentos de la oferta), YAL-46 (comparar ofertas de Pro: lo nuestro, StoreKit 2 y gateway, frente a RevenueCat, con una prueba real) y YAL-42 (ofertas y campañas de Yala Pro: Black Friday, recuperación, promocionales, con lo nuestro o con RevenueCat). Decisiones de Jürgen ya tomadas (`docs/roadmap/2.4/README.md`, fila 3): «Volver a Pro», opción A, con el precio y sin prueba. Ofertas: Jürgen se inclina por lo nuestro, pero antes va la prueba comparativa con RevenueCat, y gana lo que dé más beneficios y capacidades. Lee cada card con `tablero ver <card>` y su ticket si lo nombra (YAL-41, YAL-46, YAL-42), y mide primero en origin/2.4 que el problema siga: si una ya no pasa, no la toques y dilo en el cierre con la evidencia.

Revisado el 15-dic: ninguna está hecha.

## Qué se pide
1. YAL-41: construir «Volver a Pro» opción A (con el precio, sin prueba gratis) para quien ya tuvo Pro y no lo tiene hoy, en la página de Pro y en los momentos de la oferta que ya existen. Textos nuevos en su propia tabla (`VolverAPro.strings`, 16 idiomas). Si el punto de entrada vive en `ContentView.swift`, cambio puntual y anotado.
2. YAL-46: la comparación con una prueba real en sandbox (StoreKit Testing y, si se puede sin cuenta nueva, el SDK de RevenueCat en un prototipo que no se mergea a la app): ofertas de introducción, códigos, ofertas de recuperación, campañas, analítica, coste y lo que exige del gateway. Deja el informe y el prototipo en `docs/propuestas/ofertas-pro-revenuecat/`. No crees cuentas, claves ni proyectos de RevenueCat: si la prueba real lo necesita, queda como paso para Jürgen.
3. YAL-42: no se construye en esta sesión. La comparación termina con la recomendación y la card queda en «Espera decisión» para Jürgen: `tablero mover YAL-42 --a decision --pregunta "…" --opcion "…" --opcion "…" --recomiendo "…" --agente frank`.
4. Pruebas nuevas en `YalaTests/VolverAPro/`: quién ve «Volver a Pro» y quién «Suscribirse» (nunca tuvo, tiene hoy, venció, reembolsado).

## Cómo se sabe que está bien
- Capturas de la página de Pro para quien ya estuvo y para quien nunca tuvo Pro, en claro y oscuro; pruebas nuevas en verde.
- Comparación con tabla y recomendación en el artifact; YAL-42 en «Espera decisión» con la pregunta cerrada.
- YAL-41 y YAL-46 cerradas con `Part of` en el PR.

## Qué NO hay que tocar
- El gateway y los precios en App Store Connect: nada de servidor ni de productos nuevos. Ninguna compra real; solo sandbox.
- Datos reales de Jürgen: no se tocan. Nada en el esquema de iCloud de producción (el esquema va solo a Development; un despliegue a producción solo lo hace Dan con autorización).
- iPhone 14 de QA (cuenta real de Jürgen con TestFlight): no modificar datos existentes; datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar (la lista de lo creado y borrado va en el cierre); nada en Compartido ni en grupos; no cerrar sesión, no forzar restaurar, no desinstalar, reinstalar ni actualizar TestFlight; no conectar ni desconectar integraciones reales; ningún pago real.
- Nunca instales un build Debug sobre el Yala de TestFlight del iPhone 14: solo Debug-Dev. Nunca el iPhone 18 Pro Max personal de Jürgen.
- Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Nada de producción, App Store Connect, despliegues de gateway, web o Supabase: si algo necesita despliegue, queda anotado para Dan en el cierre.
- Nunca declares ni toques Yala/, YalaTests/, YalaUITests/ ni tickets/ enteros. Fuera del toca solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.

## Pruebas y dispositivos
- Compila UNA vez con `xcodebuild build-for-testing -jobs 2` (simulador por su id, no el genérico, y `-derivedDataPath` propio) sin simulador encendido; después enciende, corre cada prueba filtrada con `test-without-building -only-testing:…` y apaga. Recompila solo si cambia el código. Si `qa/scripts/pruebas-rapidas.sh` está en la base, es la forma normal. La suite completa, una sola vez antes del PR.
- Permiso explícito para un segundo simulador (tope 2 en la Max, 1 en la Mini) o para el iPhone 14 de QA por DeviceMCP, solo con Debug-Dev y con las reglas de arriba. Si el iPhone 14 está ocupado (candado: `python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador; no reintentes en bucle.
- Al arrancar y al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.

## Entrega
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con «Volver a Pro» antes y después con capturas, y la comparación de ofertas lado a lado con la recomendación para que Jürgen decida. El cierre lo enlaza.
- Al empezar, crea `tickets/backlog/2026-12-15-lote-p15-pro-volver-a-pro-y-ofertas.md` (card YAL-111, https://linear.app/yala-pe/issue/YAL-111); al cerrar, pásalo a `tickets/done/2026-12-15-lote-p15-pro-volver-a-pro-y-ofertas.md` con su nota (qué se hizo, capturas, «Decidido sin consultar»).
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
