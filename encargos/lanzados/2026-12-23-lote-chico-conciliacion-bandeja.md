Yala
# Lote chico de conciliación y Bandeja: «Claude, ChatGPT o Grok», aviso de signos invertidos y cuatro arreglos
---
card: YAL-732
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
pruebas-ui: si
toca: Yala/Resources/de.lproj/ConectaTuIA.strings, Yala/Resources/en-GB.lproj/ConectaTuIA.strings, Yala/Resources/en.lproj/ConectaTuIA.strings, Yala/Resources/es-419.lproj/ConectaTuIA.strings, Yala/Resources/es-AR.lproj/ConectaTuIA.strings, Yala/Resources/es-ES.lproj/ConectaTuIA.strings, Yala/Resources/es.lproj/ConectaTuIA.strings, Yala/Resources/fr.lproj/ConectaTuIA.strings, Yala/Resources/it.lproj/ConectaTuIA.strings, Yala/Resources/ja.lproj/ConectaTuIA.strings, Yala/Resources/nl.lproj/ConectaTuIA.strings, Yala/Resources/pl.lproj/ConectaTuIA.strings, Yala/Resources/pt-BR.lproj/ConectaTuIA.strings, Yala/Resources/pt-PT.lproj/ConectaTuIA.strings, Yala/Resources/pt.lproj/ConectaTuIA.strings, Yala/Resources/zh-Hans.lproj/ConectaTuIA.strings, Yala/App/Views/Accounts/Conciliador/ConciliadorResultadoView.swift, Yala/App/Services/ImageVision/VisionDraftFactory.swift, Yala/App/Views/Onboarding/Importar24/ImportarUltimoMesView.swift, Yala/App/Logic/Importar24/Importar24Texto.swift, Yala/App/Views/Inbox/BandejaEncabezado/BandejaVaciaConMascota.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorLecturaView.swift, Yala/App/DesignSystem/MascotaEsperas1/ConciliadorEspera.swift, Yala/Resources/es.lproj/LoteChicoConciliacionBandeja.strings, YalaTests/LoteChicoConciliacionBandeja/, tickets/done/lote-chico-conciliacion-bandeja.md
---

Escrito: 2026-12-23. Jürgen autorizó encolarlo ese día (t2558u: «sobre los arreglos chicos, encolala»). Es la primera de cuatro sesiones del cierre de 2.4: este lote, el lote de pruebas y repo (YAL-733), el barrido final (YAL-734) y el cierre con TestFlight (YAL-735).

## Contexto

Salen de cierres del 22 y 23-dic: la lectura de PDF de conciliación (#1673), el benchmark de modelos (#1675) y la Gota en la Bandeja, al conciliar y en «Empieza con tu último mes» (#1679, que al escribir esto sigue abierto con auto-merge). Jürgen decidió además quedarse con `gpt-6-luna` en razonamiento bajo para leer estados de cuenta (t2559u): no cambies el modelo.

Al arrancar, mira si #1679 ya entró en `origin/2.4`. Si no entró, el gate de abajo lo espera una vez antes del build. La Gota en esas pantallas vive en `Yala/App/DesignSystem/MascotaEsperas1/`.

## Qué hay que hacer

1. **«Apunta desde tu IA» nombra a los tres asistentes** (t2549u): la clave `conectaTuIA.inbox.message` dice hoy «Dile a Claude «apunta 25 de almuerzo» y llega aquí.». Cámbiala para que diga «Claude, ChatGPT o Grok», en los 16 idiomas del repo (`Yala/Resources/<idioma>.lproj/ConectaTuIA.strings`). En `es`, `es-419` y `es-ES`, español neutro latinoamericano («Dile a Claude, ChatGPT o Grok «apunta 25 de almuerzo» y llega aquí.»); en `es-AR` conserva el voseo que ya usa; en los demás, natural en cada idioma. No cambies el título `conectaTuIA.inbox.title`.
2. **Aviso si una tarjeta entra con los signos al revés** (`h-f6f364adf7`): el banco imprime los consumos en positivo y, si el modelo lo copia, la página entera de una tarjeta entra como ingresos y nada avisa. Cuando la cuenta conciliada es una tarjeta y casi todos los movimientos leídos entran como ingreso, muestra un aviso claro en el resultado de la conciliación para que la persona lo revise antes de guardar. No inviertas los signos por tu cuenta. Elige un umbral razonable (por ejemplo, más del 80 % de ingresos con varios movimientos) y anótalo.
3. **Nombre a las transferencias que salen sin él** (`h-236eb7d457`): `gpt-6-luna` a veces deja sin nombre las transferencias leídas. Si una transferencia leída llega sin comercio ni nota, dale un nombre por defecto («Transferencia», traducido), en el punto donde se arma la nota de lo leído (probablemente `VisionDraftFactory.buildNote`; confírmalo). No pises un nombre que sí vino.
4. **«Empieza con tu último mes» distingue el tiempo agotado** (`h-1d862845d8`): hoy dice «La página N no se lee bien» también cuando la página se quedó sin tiempo. Usa lo que ya hace el conciliador: `L10n.Importar24.failedReasons(fallidas, timedOut: lector.paginasPorTiempo)` y las cadenas `importar24.read.timedOut.*` («La página 2 tardó demasiado en leerse. Intenta de nuevo.»). Está en `ImportarUltimoMesView.swift` (casos `.parcial` y `.fallo` del desenlace).
5. **La Bandeja vacía con la letra más grande** (`h-62165143bf`): con el texto más grande de accesibilidad, el mensaje de la Bandeja vacía se corta abajo (`BandejaVaciaConMascota.swift`, con y sin mascota). Que se lea entero, con desplazamiento si hace falta.
6. **El gesto final de la mascota al conciliar** (`h-972868beb3`): al conciliar, el gesto de «lo hizo» casi no se ve porque al terminar el último paso la pantalla pasa al resultado. Dale tiempo visible a ese gesto (por ejemplo, la misma duración mínima de 0,8 s antes de pasar al resultado), sin alargar de más la espera. Con «Reducir movimiento», sin demora extra.
7. Textos nuevos: en una tabla propia `LoteChicoConciliacionBandeja.strings` en los 16 idiomas (solo `es` va en `toca:`; crea las demás igual). Pruebas nuevas en `YalaTests/LoteChicoConciliacionBandeja/`: el aviso de signos solo en tarjeta y con casi todo ingreso, el nombre por defecto de la transferencia, y el mensaje de tiempo agotado en «Empieza con tu último mes».
8. Capturas de antes y después de lo que se ve (claro y oscuro; la Bandeja vacía con la letra más grande), en `capturas/` del worktree. Nota del trabajo en `tickets/done/lote-chico-conciliacion-bandeja.md`.

## Qué NO hay que tocar

- El modelo y el esfuerzo de lectura de estados de cuenta, `gateway/`, `webapp/` y `Web/`.
- El motor de la conciliación (`ConciliadorMotor.swift`, `ConciliadorLogica.swift`, `ConciliadorModelo.swift`) y `ConciliadorView.swift`: los trabajan la conciliación con IA y la de cuotas, en curso o en cola. Si algo exige tocarlos, haz el cambio mínimo y dilo en el cierre.
- `EstadoDeCuentaLector.swift` (lo toca la conciliación de cuotas) e `InboxView.swift`.
- `docs/diseno/conecta-tu-ia/` y las maquetas.

## Cómo se sabe que está bien

«Apunta desde tu IA» nombra a Claude, ChatGPT o Grok en todos los idiomas; una tarjeta leída con casi todo como ingreso muestra el aviso; una transferencia sin nombre sale como «Transferencia»; «Empieza con tu último mes» dice que la página tardó demasiado cuando se acabó el tiempo; la Bandeja vacía se lee entera con la letra más grande; el gesto de «lo hizo» se alcanza a ver. Pruebas nuevas en verde, capturas de antes y después, y PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Gate después del CI del PR anterior: justo antes del gate, mirar si el PR anterior (en especial #1679) sigue en CI. Si sigue, esperar a que entre y rebasar una sola vez, con el simulador apagado. Si `2.4` no se movió, seguir de frente. Si ese CI falla, no esperar: rebasar con lo que haya y seguir.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

- **#1679 sin mergear al empezar** (GitHub canceló dos tandas de unit). Consultado: Frank (bot) eligió llevar sus tres commits
  en esta rama, sin reescribirlos, y no tocar ese PR.
- **Umbral del aviso de signos:** tarjeta de crédito, 5 movimientos o más y más del 80 % en positivo, en el total o en una
  página. Por página, porque el error es de página y en un documento de tres el total no llegaría.
- **Dónde sale el aviso:** en el resultado y en «no hay registros de ese mes», desde donde también se guarda.
- **Qué hace el aviso:** solo avisa y dice cómo arreglarlo (Bandeja y cambiar a gasto). No cambia signos.
- **Qué es una transferencia sin nombre:** la lectura no trae el tipo. Lo que lo dice en el medio de pago o el tipo y, en una
  lista, lo que llega sin comercio, sin nota y sin tipo de comercio.
- **`ConciliadorModelo.swift`:** dos líneas, porque el nombre y el gesto final se deciden ahí. El emparejado no cambia.
- **Gesto final:** 0,8 s, el mismo mínimo que un paso; con «Reducir movimiento», nada.
- **La Bandeja vacía:** con texto de accesibilidad ya se desplazaba entera (medido en iPhone 17 Pro). Donde se cortaba es en
  un iPhone SE con la letra más grande del ajuste normal: ahí la Gota pasa a su globo (como con texto de accesibilidad) y, si aún no cabe, se desplaza.
