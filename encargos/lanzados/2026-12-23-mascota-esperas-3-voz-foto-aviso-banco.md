Yala
# Mascota 3/4: la Gota en el registro por voz, la foto y el aviso del banco
---
card: YAL-727
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
pruebas-ui: si
toca: Yala/App/Views/Voice/VoiceRecordingView.swift, Yala/App/Views/Image/ImageSelectionView.swift, Yala/App/Views/Groups/Captura/GroupPhotoCaptureView.swift, Yala/App/Views/DividirBoleta/DividirBoletaSteps.swift, Yala/App/Views/Onboarding/PrimerosPasos/RecordTutorialView.swift, Yala/App/Views/Inbox/BandejaDesdeNotificacion/BuscandoAvisoBancoView.swift, Yala/App/DesignSystem/MascotaEsperas3/, Yala/Resources/de.lproj/MascotaEsperas3.strings, Yala/Resources/en-GB.lproj/MascotaEsperas3.strings, Yala/Resources/en.lproj/MascotaEsperas3.strings, Yala/Resources/es-419.lproj/MascotaEsperas3.strings, Yala/Resources/es-AR.lproj/MascotaEsperas3.strings, Yala/Resources/es-ES.lproj/MascotaEsperas3.strings, Yala/Resources/es.lproj/MascotaEsperas3.strings, Yala/Resources/fr.lproj/MascotaEsperas3.strings, Yala/Resources/it.lproj/MascotaEsperas3.strings, Yala/Resources/ja.lproj/MascotaEsperas3.strings, Yala/Resources/nl.lproj/MascotaEsperas3.strings, Yala/Resources/pl.lproj/MascotaEsperas3.strings, Yala/Resources/pt-BR.lproj/MascotaEsperas3.strings, Yala/Resources/pt-PT.lproj/MascotaEsperas3.strings, Yala/Resources/pt.lproj/MascotaEsperas3.strings, Yala/Resources/zh-Hans.lproj/MascotaEsperas3.strings, YalaTests/MascotaEsperas3/, tickets/done/mascota-esperas-3-voz-foto-aviso-banco.md
---

Escrito: 2026-12-23. Jürgen autorizó encolarlo ese día («Si»).

## Contexto común a las cuatro sesiones de la mascota

Jürgen aprobó el 22-dic-2026 las maquetas de la mascota (la Gota) en la Bandeja vacía, las esperas y los asistentes, y el orden de construcción en cuatro sesiones aparte. Esta es la sesión 3 de 4. La decisión completa, con lo elegido en cada vuelta, está en `docs/propuestas/2026-12-22-maquetas-bandeja-y-esperas/decision.md` (léela entera). Las maquetas están en la misma carpeta: `index.html` (lienzo), `project/<código>.dc.html` (cada pantalla) y `referencias/`.

Reglas que valen para todas:
- Con la mascota apagada, la pantalla queda como hoy. Con «Reducir movimiento», la Gota quieta.
- La Gota grande va con `.mascotaContexto(.bienvenida)`. 160 pt es un lado nuevo (hoy el mayor es `MascotaLado.grande`, 96 pt, en `Yala/App/DesignSystem/Mascota/MascotaReglas.swift`).
- Textos nuevos: en los 16 idiomas, en una tabla `.strings` **nueva y propia de esta sesión** (el proyecto usa grupos sincronizados, así que los archivos nuevos entran solos). No edites tablas de textos que ya existen si puedes evitarlo.
- Piezas nuevas de la Gota (tamaños, animaciones, dibujos): en una carpeta nueva propia de esta sesión. No cambies `MascotaReglas.swift`, `MascotaGota.swift`, `MascotaPose.swift` ni otras piezas comunes de la mascota salvo que sea imprescindible; si lo es, haz el cambio mínimo y dilo en el cierre.
- Las sesiones 1, 2 y 4 trabajan sobre otras pantallas. Respeta el diseño aprobado; no hace falta volver a pedir aprobación de diseño.
- Capturas de antes y después (claro y oscuro) de cada pantalla, dejadas en `capturas/` del worktree y subidas a la card al cerrar.

## Qué hay que hacer

1. **D1 · Registro por voz** (`Yala/App/Views/Voice/VoiceRecordingView.swift`): la Gota grande escucha, piensa y trae el papel; sustituye a la de 28 pt y al círculo del micrófono. Vale igual en Primeros pasos, con la franja de cortesía.
2. **C4 · Foto, foto en grupo y boleta** (`ImageSelectionView`, `GroupPhotoCaptureView`, `DividirBoletaReadingStep` en `DividirBoletaSteps.swift`): la Gota asomada a la foto, sin ruedita. Haz una pieza de foto en tu carpeta propia y úsala en las tres.
3. **D2 · Foto de práctica** (`RecordTutorialView` → `ImageSelectionView`): la pieza de C4 con la franja.
4. **C5 · Buscar el aviso del banco, versión compacta** (`Yala/App/Views/Inbox/BandejaDesdeNotificacion/BuscandoAvisoBancoView.swift`): A3 aparece mientras busca el movimiento, con los registros debajo, en tamaño **compacto** dentro de la tarjeta del aviso. Al llegar, la Gota despierta y la fila entra primera; si no llega, queda despierta con «Reintentar». Mientras se ve, no sale la Gota que explica la Bandeja (`explanatoryText` de `InboxView`): nunca dos a la vez. Si para eso hace falta un cambio mínimo en `InboxView.swift`, hazlo y dilo en el cierre (hay PR abiertos que tocan ese archivo: rebasa y resuelve tú). Textos nuevos: «¡Llegó!», «Revísalo y guárdalo.» y «Todavía no llega». La cara `dormido` ya existe en `MascotaCara`; habría que dibujar las «z» y el sitio donde descansa.
5. Pruebas nuevas en `YalaTests/MascotaEsperas3/`: estados de la voz, pieza de foto, y los estados de C5 (buscando, llegó, no llegó) con la regla de nunca dos Gotas a la vez.
6. Deja la nota del trabajo en `tickets/done/mascota-esperas-3-voz-foto-aviso-banco.md`.

## Qué NO hay que tocar

- La lógica de transcripción, de lectura de imágenes o del aviso del banco.
- La práctica con Yala IA y el primer registro, que ya llevan la Gota.
- La Bandeja vacía (sesión 1), los asistentes (sesión 2) y entrar a tu cuenta, iCloud, nube, divisa e invitación (sesión 4).
- `gateway/`, `webapp/` y `Web/`.

## Cómo se sabe que está bien

El registro por voz muestra la Gota grande escuchando, pensando y trayendo el papel; la foto, la foto en grupo, la boleta y la foto de práctica muestran la Gota asomada sin ruedita; al buscar el aviso del banco sale la Gota dormida compacta con los registros debajo, despierta al llegar o con «Reintentar», y nunca junto a la Gota que explica la Bandeja. Con la mascota apagada se ve la pantalla de hoy y con «Reducir movimiento» la Gota quieta. Pruebas nuevas en verde, capturas de antes y después en claro y oscuro iguales a las maquetas, y PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Gate después del CI del PR anterior: justo antes del gate, mirar si el PR anterior sigue en CI. Si sigue, esperar a que entre y rebasar una sola vez, con el simulador apagado. Si `2.4` no se movió, seguir de frente. Si ese CI falla, no esperar: rebasar con lo que haya y seguir.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en autónomo: las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cuánto se ve «trae el papel» en la voz?** → 0,8 s como mínimo, solo con la mascota encendida.
Por qué: preparar el registro es instantáneo y el papel no se vería; es el mínimo que Jürgen fijó para conciliar. La pausa va
antes de crear los borradores: si se cancela ahí, no queda nada en la Bandeja. Alternativa descartada: sin pausa, porque el
gesto pedido no saldría nunca.

**D2 · ¿La foto de práctica termina con la Gota trayendo el papel, como en la maqueta?** → No: es la pieza de la foto con la
franja, y al leer pasa a «Esto leí» como hoy.
Por qué: el encargo la describe así y deja fuera la lógica de lectura de imágenes. Alternativa descartada: 2 s más de espera.

**D3 · ¿Qué interruptor manda?** → Voz y foto, `.ia` (solo la maestra), como la Gota chica de hoy. El aviso del banco,
`.vaciosErroresCarga`, como la Bandeja vacía a la que sustituye.
Por qué: es donde ya está cada una. Con el interruptor apagado, cada pantalla es la de hoy.

**D4 · ¿Quién dice que el movimiento llegó?** → La propia Bandeja, al encontrar el borrador que se buscaba y solo si la
búsqueda se había llegado a ver. Dura 2,6 s. `BusquedaAvisoBanco` no se toca.
Por qué: si el movimiento ya estaba, «¡Llegó!» sobra. Alternativa descartada: un estado nuevo en la búsqueda.

**D5 · ¿Y si no hay ningún registro?** → La misma escena, a su tamaño, en el sitio del vacío.
Por qué: sin registros debajo no hay lista que respetar y la tarjeta compacta quedaría sola arriba.

**D6 · Texto de accesibilidad y pantallas bajas** → En la voz, la Gota toma el sitio que queda en la hoja (de 64 a 120 pt
escuchando, hasta 150 procesando; 96 con texto de accesibilidad); en la foto, el conjunto baja al 85 % o al 70 % si no
cabe; en el aviso, la escena va encima del texto.
Por qué: el texto manda.

**D7 · La cara dormida** → `MascotaDibujo` gana una entrada, `pintarPersonaje`, que pinta cuerpo y cara sin objeto.
Por qué: la cara ya existe, pero ningún estado la usa y pintarla era privado. Alternativa descartada: copiar el dibujo.

**D8 · Orden de la fila que llega** → El de siempre (por fecha), con el desplazamiento y el resalte que ya tiene.
Por qué: lo recién llegado es lo más nuevo y sale primero; forzar otro orden cambiaría la lista.
