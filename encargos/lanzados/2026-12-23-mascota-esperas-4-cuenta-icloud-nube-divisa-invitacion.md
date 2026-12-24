Yala
# Mascota 4/4: la Gota al entrar a tu cuenta, en iCloud, la nube, la divisa y la invitación
---
card: YAL-728
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
pruebas-ui: si
toca: Yala/App/Views/Onboarding/WelcomePrivateICloudGateView.swift, Yala/App/Views/Onboarding/WelcomeGroupsGateView.swift, Yala/App/Views/Onboarding/WelcomeCloudSignInView.swift, Yala/App/Views/Groups/FullModeActivationFinaleView.swift, Yala/App/Views/Onboarding/RestoreProgressView.swift, Yala/App/Views/Settings/CloudProgressStepsView.swift, Yala/App/Views/Accounts/CambioDeDivisa/CambioDeDivisaPantalla.swift, Yala/App/Views/Onboarding/WelcomeInviteOpeningView.swift, Yala/App/DesignSystem/MascotaEsperas4/, Yala/Resources/de.lproj/MascotaEsperas4.strings, Yala/Resources/en-GB.lproj/MascotaEsperas4.strings, Yala/Resources/en.lproj/MascotaEsperas4.strings, Yala/Resources/es-419.lproj/MascotaEsperas4.strings, Yala/Resources/es-AR.lproj/MascotaEsperas4.strings, Yala/Resources/es-ES.lproj/MascotaEsperas4.strings, Yala/Resources/es.lproj/MascotaEsperas4.strings, Yala/Resources/fr.lproj/MascotaEsperas4.strings, Yala/Resources/it.lproj/MascotaEsperas4.strings, Yala/Resources/ja.lproj/MascotaEsperas4.strings, Yala/Resources/nl.lproj/MascotaEsperas4.strings, Yala/Resources/pl.lproj/MascotaEsperas4.strings, Yala/Resources/pt-BR.lproj/MascotaEsperas4.strings, Yala/Resources/pt-PT.lproj/MascotaEsperas4.strings, Yala/Resources/pt.lproj/MascotaEsperas4.strings, Yala/Resources/zh-Hans.lproj/MascotaEsperas4.strings, YalaTests/MascotaEsperas4/, tickets/done/mascota-esperas-4-cuenta-icloud-nube-divisa-invitacion.md
---

Escrito: 2026-12-23. Jürgen autorizó encolarlo ese día («Si»).

## Contexto común a las cuatro sesiones de la mascota

Jürgen aprobó el 22-dic-2026 las maquetas de la mascota (la Gota) en la Bandeja vacía, las esperas y los asistentes, y el orden de construcción en cuatro sesiones aparte. Esta es la sesión 4 de 4. La decisión completa, con lo elegido en cada vuelta, está en `docs/propuestas/2026-12-22-maquetas-bandeja-y-esperas/decision.md` (léela entera). Las maquetas están en la misma carpeta: `index.html` (lienzo), `project/<código>.dc.html` (cada pantalla) y `referencias/`.

Reglas que valen para todas:
- Con la mascota apagada, la pantalla queda como hoy. Con «Reducir movimiento», la Gota quieta.
- La Gota grande va con `.mascotaContexto(.bienvenida)`. 160 pt es un lado nuevo (hoy el mayor es `MascotaLado.grande`, 96 pt, en `Yala/App/DesignSystem/Mascota/MascotaReglas.swift`).
- Textos nuevos: en los 16 idiomas, en una tabla `.strings` **nueva y propia de esta sesión** (el proyecto usa grupos sincronizados, así que los archivos nuevos entran solos). No edites tablas de textos que ya existen si puedes evitarlo.
- Piezas nuevas de la Gota (tamaños, animaciones, dibujos): en una carpeta nueva propia de esta sesión. No cambies `MascotaReglas.swift`, `MascotaGota.swift`, `MascotaPose.swift` ni otras piezas comunes de la mascota salvo que sea imprescindible; si lo es, haz el cambio mínimo y dilo en el cierre.
- Las sesiones 1, 2 y 3 trabajan sobre otras pantallas. Respeta el diseño aprobado; no hace falta volver a pedir aprobación de diseño.
- Capturas de antes y después (claro y oscuro) de cada pantalla, dejadas en `capturas/` del worktree y subidas a la card al cerrar.

## Qué hay que hacer

1. **D3 · Entrar a tu cuenta** (`WelcomePrivateICloudGateView`, `WelcomeGroupsGateView`, `WelcomeCloudSignInView`): una pieza para revisar, comprobar, verificar, crear y conectar. También para `FullModeActivationFinaleView` («Activando tu cuenta…»).
2. **C1 · Restaurar desde iCloud** (`RestoreProgressView`): Gota grande y cifras con nombre. Texto nuevo al final: «¡Tus datos volvieron!»
3. **C3 · Activar la nube o volver a iCloud** (`CloudProgressStepsView`): Gota chica que baja de paso en paso (como B2 del lienzo).
4. **C2 · Cambiar la divisa** (`CambioDeDivisaPantalla`): Gota sentada en la tarjeta; el resto queda igual.
5. **C6 · Abrir una invitación** (`WelcomeInviteOpeningView`): Gota con el sobre en lugar de la ruedita; el logo se queda.
6. Pruebas nuevas en `YalaTests/MascotaEsperas4/` de las piezas y de que con la mascota apagada se usa la pantalla de hoy.
7. Deja la nota del trabajo en `tickets/done/mascota-esperas-4-cuenta-icloud-nube-divisa-invitacion.md`.

## Qué NO hay que tocar

- La lógica de cuenta, iCloud, nube, cambio de divisa e invitaciones: solo cambia lo que se ve mientras espera.
- Sin mascota: cerrar sesión, borrar datos o la cuenta, exportar, los botones que cargan, «Preparando tu dirección…» y las esperas de borrado.
- La Bandeja vacía, el conciliador y «Empieza con tu último mes» (sesión 1), los asistentes (sesión 2), y la voz, la foto y el aviso del banco (sesión 3).
- `gateway/`, `webapp/` y `Web/`.

## Cómo se sabe que está bien

Entrar a tu cuenta, restaurar desde iCloud, activar la nube, cambiar la divisa y abrir una invitación muestran la Gota como en su maqueta aprobada, con los textos nuevos; con la mascota apagada se ve la pantalla de hoy y con «Reducir movimiento» la Gota quieta. Pruebas nuevas en verde, capturas de antes y después en claro y oscuro iguales a las maquetas, y PR a `2.4` en auto-merge.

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

## Paso 0

Verificado en `origin/2.4` (92d40ed9c): las ocho pantallas siguen con la ruedita de siempre; nada estaba resuelto.

- **Piezas propias, sin tocar las comunes.** La sesión 1 tiene una Gota de espera parecida en un PR que aún no entró; aquí va una propia en `MascotaEsperas4/`, con otros nombres, para no depender de él.
- **Interruptores:** la bienvenida, Restaurar y la invitación miran `.bienvenida`; la divisa y la nube, `.vaciosErroresCarga` (como la sesión 1 en el conciliador).
- **Un gesto por espera (D3):** revisar iCloud, `ayuda`; comprobar y verificar, `pensando`; crear y activar, `propone`; conectar, `sincronizando` y al 100 % `loHizo`.
- **Siguen sin Gota**, por «sin mascota al borrar o cerrar sesión»: los borrados de la puerta de iCloud, y en la de Grupos «dejando el dispositivo listo» (cierra sesión y sube cambios). En la nube, mientras el paso activo es borrar lo de antes en iCloud, queda la ruedita y la Gota entra en el siguiente.
- **«¡Tus datos volvieron!» solo si volvió algo.** Si iCloud termina sin datos, se queda «Sincronización completada»; al agotarse el tiempo, el texto de hoy.
- **Grupos en la tarjeta de cifras** solo si hay (hoy también salían); las otras cuatro filas, siempre, con «–».
- **Texto de accesibilidad:** la Gota grande baja a 96 pt; en la nube, donde la fila no da sitio, queda la lista de hoy.
