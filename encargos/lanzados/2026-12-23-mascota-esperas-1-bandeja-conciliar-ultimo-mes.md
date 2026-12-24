Yala
# Mascota 1/4: la Gota en la Bandeja vacía, «Conciliar con tu banco» y «Empieza con tu último mes»
---
card: YAL-725
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
pruebas-ui: si
toca: Yala/App/Views/Inbox/BandejaEncabezado/BandejaVaciaConMascota.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorLecturaView.swift, Yala/App/Views/Onboarding/Importar24/ImportarUltimoMesPasos.swift, Yala/App/DesignSystem/MascotaEsperas1/, Yala/Resources/de.lproj/MascotaEsperas1.strings, Yala/Resources/en-GB.lproj/MascotaEsperas1.strings, Yala/Resources/en.lproj/MascotaEsperas1.strings, Yala/Resources/es-419.lproj/MascotaEsperas1.strings, Yala/Resources/es-AR.lproj/MascotaEsperas1.strings, Yala/Resources/es-ES.lproj/MascotaEsperas1.strings, Yala/Resources/es.lproj/MascotaEsperas1.strings, Yala/Resources/fr.lproj/MascotaEsperas1.strings, Yala/Resources/it.lproj/MascotaEsperas1.strings, Yala/Resources/ja.lproj/MascotaEsperas1.strings, Yala/Resources/nl.lproj/MascotaEsperas1.strings, Yala/Resources/pl.lproj/MascotaEsperas1.strings, Yala/Resources/pt-BR.lproj/MascotaEsperas1.strings, Yala/Resources/pt-PT.lproj/MascotaEsperas1.strings, Yala/Resources/pt.lproj/MascotaEsperas1.strings, Yala/Resources/zh-Hans.lproj/MascotaEsperas1.strings, YalaTests/MascotaEsperas1/, tickets/done/mascota-esperas-1-bandeja-conciliar-ultimo-mes.md
---

Escrito: 2026-12-23. Jürgen autorizó encolarlo ese día («Si»).

## Contexto común a las cuatro sesiones de la mascota

Jürgen aprobó el 22-dic-2026 las maquetas de la mascota (la Gota) en la Bandeja vacía, las esperas y los asistentes, y el orden de construcción en cuatro sesiones aparte. Esta es la sesión 1 de 4. La decisión completa, con lo elegido en cada vuelta, está en `docs/propuestas/2026-12-22-maquetas-bandeja-y-esperas/decision.md` (léela entera). Las maquetas están en la misma carpeta: `index.html` (lienzo), `project/<código>.dc.html` (cada pantalla) y `referencias/`.

Reglas que valen para todas:
- Con la mascota apagada, la pantalla queda como hoy. Con «Reducir movimiento», la Gota quieta.
- La Gota grande va con `.mascotaContexto(.bienvenida)`. 160 pt es un lado nuevo (hoy el mayor es `MascotaLado.grande`, 96 pt, en `Yala/App/DesignSystem/Mascota/MascotaReglas.swift`).
- Textos nuevos: en los 16 idiomas, en una tabla `.strings` **nueva y propia de esta sesión** (el proyecto usa grupos sincronizados, así que los archivos nuevos entran solos). No edites tablas de textos que ya existen si puedes evitarlo.
- Piezas nuevas de la Gota (tamaños, animaciones, dibujos): en una carpeta nueva propia de esta sesión. No cambies `MascotaReglas.swift`, `MascotaGota.swift`, `MascotaPose.swift` ni otras piezas comunes de la mascota salvo que sea imprescindible; si lo es, haz el cambio mínimo y dilo en el cierre.
- Las sesiones 2, 3 y 4 trabajan sobre otras pantallas. Respeta el diseño aprobado; no hace falta volver a pedir aprobación de diseño.
- Capturas de antes y después (claro y oscuro) de cada pantalla, dejadas en `capturas/` del worktree y subidas a la card al cerrar.

## Qué hay que hacer

1. **A1 · Bandeja vacía, «Todo cae en la alcancía»** (`Yala/App/Views/Inbox/BandejaEncabezado/BandejaVaciaConMascota.swift`):
   - La Gota centrada (160 pt en la maqueta) y seis fichas de 48 pt en arco: voz, fotos, correo, Apple Pay, Siri y pagos planificados. Cada una cae por la ranura y la Gota da un saltito al final.
   - La animación pasa **una vez** al abrir (en la maqueta se repite cada 8 s solo para verla).
   - Textos: «Sin borradores pendientes» y «Aquí llega lo que apunté por ti: voz, fotos, correo, Apple Pay, Siri y pagos planificados.» La cadena es `mascotaBandeja.pestanas.bandeja.vacio` (hoy dice «Aquí llega lo que apunte por ti: voz, fotos, Apple Pay, Siri y pagos planificados.», sin «correo»); pon el texto aprobado en tu tabla propia `MascotaEsperas1.strings` y úsalo aquí, sin editar `MascotaBandeja.strings`.
   - La tarjeta «Apunta desde tu IA» sigue debajo, con sus mismas condiciones.
2. **B1 · «Conciliar con tu banco», «Trabaja contigo»** (`Yala/App/Views/Accounts/Conciliador/ConciliadorLecturaView.swift`):
   - La Gota grande arriba, título y cuenta centrados, y la tarjeta de pasos con el activo en negrita y un detalle debajo.
   - Un gesto por paso, todos ya dibujados: `pensando`, `propone`, `cuentaSinTomarPartido`, `ayuda` y `loHizo`. Quedan los cuatro pasos de la maqueta («los pasos actuales están bien»).
   - Duración mínima de 0,8 s en cada uno de los tres últimos pasos (2,4 s como mucho), porque comparar es casi instantáneo y sin eso los gestos no se ven.
3. **U1 · «Empieza con tu último mes»** (`Importar24PasoLeer`, en `Yala/App/Views/Onboarding/Importar24/ImportarUltimoMesPasos.swift`): la misma idea de B1, con los tres pasos visibles desde el principio.
4. Pruebas nuevas en la subcarpeta propia `YalaTests/MascotaEsperas1/`: la animación de A1 pasa una sola vez, la duración mínima de los pasos de B1, y que con la mascota apagada se use la pantalla de hoy.
5. Deja la nota del trabajo en `tickets/done/mascota-esperas-1-bandeja-conciliar-ultimo-mes.md`.

## Qué NO hay que tocar

- La lógica del conciliador (motor, lectura de PDF, IA) ni `ConciliadorView.swift`: la conciliación inteligente con IA y la de cuotas están en curso o en cola sobre esos archivos.
- `InboxView.swift`, salvo que sea imprescindible para pasar un dato a `BandejaVaciaConMascota`; hay PR abiertos que lo tocan.
- Los asistentes, la voz, la foto, el aviso del banco y las demás esperas: van en las sesiones 2, 3 y 4.
- A3 «Descansa en su bandeja»: guardada para más adelante.
- `gateway/`, `webapp/` y `Web/`.

## Cómo se sabe que está bien

La Bandeja vacía muestra la Gota centrada con las seis fichas que caen una vez al abrir y el texto aprobado; «Conciliar con tu banco» y «Empieza con tu último mes» muestran la Gota grande, los pasos con sus gestos y la duración mínima en B1; con la mascota apagada se ve la pantalla de hoy y con «Reducir movimiento» la Gota quieta. Pruebas nuevas en verde, capturas de antes y después en claro y oscuro iguales a la maqueta, y PR a `2.4` en auto-merge.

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
