Yala
# Mascota: burbuja de ayuda y altura libre al esconderla
---
card: YAL-815
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
toca: Yala/App/Views/Shared/MascotaEscondible/, Yala/App/Views/Shared/GotaVivaSobreElMas.swift, Yala/App/Views/Shared/BotonMas.swift, Yala/App/Views/Shared/FABStackView.swift, Yala/App/Views/Panel/PanelView.swift, Yala/Utils/DataWipeService.swift, YalaTests/DataWipeServiceTests.swift, YalaTests/MascotaEscondible/, YalaTests/MascotaBurbujaYAltura/, YalaUITests/MascotaEscondible/, tickets/done/2026-12-28-mascota-burbuja-y-altura-libre.md
---

## Contexto

Escrito el 2026-12-28. Jürgen aprobó este cambio el 28-dic (t2595u). Trabaja sobre `origin/2.4`.

Desde el PR #1732, la mascota flota encima del «+» y, si se empuja a la derecha, queda asomada como una pestaña en el borde derecho, siempre a la misma altura. Tocar la pestaña o arrastrarla a la izquierda la devuelve sin abrir Yala IA. Hoy nada en la app le cuenta al usuario que puede esconderla. Ver `tickets/done/2026-12-27-mascota-escondible-borde-derecho.md`.

Dónde está: `Yala/App/Views/Shared/MascotaEscondible/` (vista y lógica), montado por `BotonMas.swift`; la mascota visible es `GotaVivaSobreElMas.swift`. `FABStackView` es compartido por Panel, Estadísticas y Registros, y `GroupsContainerView` monta `BotonMas` directamente. Las seis páginas de la raíz siguen montadas: la visibilidad real la da `\.isRootPageShown` junto con la fase de la escena.

Este encargo es independiente de `lote-hallazgos-28-dic` y no comparte archivos con él.

## Qué se pide

1. **Primera burbuja.** La primera vez que el usuario ve de verdad la mascota visible en el Panel, muestra junto a ella una burbujita discreta: «Tócame para hablar conmigo o deslízame a la derecha para esconderme». Solo en el Panel y solo cuando el Panel y la mascota están realmente a la vista; no la consumas en una página montada detrás de otra, con el abanico del «+» abierto o con la mascota apagada. Para identificar el Panel, márcalo desde `PanelView.swift` (por ejemplo con un valor de entorno definido en `MascotaEscondible/`) o pasa un parámetro con valor por defecto. Aparece una única vez: se descarta al tocar la burbuja, al interactuar con la mascota o al cerrarla. Si el usuario ya la deslizó alguna vez al borde derecho, no vuelve a salir nunca. No es modal: no bloquea el resto del Panel.

2. **Segundo y último aviso a los 7 días.** Si pasaron 7 días desde que el usuario vio la primera burbuja y vuelve a ver el Panel sin haber deslizado nunca la mascota al borde derecho, muestra por segunda y última vez una burbujita más corta, solo con el aviso de esconderla: «Deslízame a la derecha si quieres esconderme». Después de esa segunda vez, ya nunca más vuelve a salir. Registra como escondida alguna vez cualquier ocultamiento, también desde otra pantalla y con la acción de VoiceOver; si el usuario ya la tiene escondida al actualizar la app, considéralo igual y no le muestres avisos.

3. **Persistencia.** Guarda en el teléfono la fecha de la primera burbuja, cuántas se mostraron, si el usuario la escondió alguna vez y la altura elegida, con el mismo mecanismo `@AppStorage` de `MascotaEscondibleLogic.clave`. Agrega las claves nuevas a `DataWipeService.removeUserPreferenceKeys`, junto a la clave actual, y ajusta su prueba.

4. **Altura libre de la pestaña escondida.** Cuando la mascota está escondida en el borde derecho, permite arrastrar la pestaña verticalmente hacia arriba o hacia abajo, siguiendo al dedo, dentro del área segura. Guarda la altura elegida de forma persistente para que siga ahí al cambiar de pantalla, al cerrar y abrir la app y al volver a esconderla. Usa una posición relativa o recorta el valor para que siga dentro del área segura al girar el teléfono, en iPad y en el Duo. Asegura que la pestaña desplazada reciba los toques y no se recorte fuera del marco actual. Sin altura guardada, conserva la posición actual. Distingue los gestos: el arrastre vertical solo cambia la altura; tocar la pestaña sigue devolviendo la mascota encima del «+» sin abrir Yala IA; arrastrarla a la izquierda la sigue devolviendo.

5. **Textos.** Español neutro latinoamericano y los 16 idiomas, en su propio bloque (puedes usar la tabla propia `MascotaEscondible.strings`). El catálogo `Yala/Resources` no se reserva.

6. **Diseño y Mobbin (regla de Jürgen del 17-dic).** Busca de 2 a 4 referencias en Mobbin para tooltips o burbujas de descubrimiento discretas y para pestañas laterales movibles, y cítalas en el artifact de cierre (app y qué tomas de cada una). Usa el Design System de Yala, sin degradados. Revisa modo claro y oscuro, «Reducir movimiento» (sin animación), Dynamic Type e idiomas de derecha a izquierda. Con VoiceOver, la burbuja se puede leer y cerrar, y la pestaña ofrece acciones de accesibilidad para subirla y bajarla.

7. **Pruebas.** Unitarias en `YalaTests/MascotaBurbujaYAltura/` (o `YalaTests/MascotaEscondible/`) con reloj inyectable: primera aparición solo en el Panel, descarte, persistencia, nada antes de 7 días, segundo aviso a los 7 días, nunca un tercero, ningún aviso después de esconderla, límites del área segura, persistencia de la altura y separación entre arrastre vertical y horizontal. Ajusta las pruebas existentes de `YalaTests/MascotaEscondible/` y `YalaUITests/MascotaEscondible/` si hace falta.
   - Permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP (tope: 2 simuladores en la Max, 1 en la Mini). Compila una vez y corre las pruebas filtradas sin recompilar.
   - Deja capturas de antes y después en `capturas/`.

8. **Cierre y entrega.** Commits y PR sin firma de IA (el hook la rechaza). Deja la nota en `tickets/done/2026-12-28-mascota-burbuja-y-altura-libre.md` y termina con `/cerrar-total` (cierre autónomo). Al cerrar, apaga y limpia los simuladores que usó esta sesión, y borra el DerivedData de su worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR ya se mergeó. No toques el DerivedData ni las cachés de otro worktree vivo.

## Qué NO hay que tocar

- El toque, la pulsación larga y el abanico del «+», ni lo que hace tocar la mascota visible.
- La posición de la mascota visible: sigue encima del «+».
- El dibujo de la mascota, la app web y los archivos de `lote-hallazgos-28-dic`.
- En `PanelView.swift` y `FABStackView.swift` haz solo el cambio mínimo para identificar el Panel.

## Cómo se sabe que está bien

La burbuja sale en el Panel como máximo dos veces, con las reglas anteriores; la pestaña escondida se puede dejar a cualquier altura del área segura y la recuerda; tocar la pestaña devuelve la mascota sin abrir Yala IA; las pruebas pasan.

## Paso 0 — decisiones

> Resueltas en semi, sin nadie delante: lo menor y reversible se da por bueno. Se discute en el PR.

**D1 · ¿Cabe en un PR?** → Sí. Por qué: dos piezas pequeñas dentro de `MascotaEscondible/` y cambios mínimos en `BotonMas` y `PanelView`. Descartado: partir burbuja y altura, que tocan la misma vista.

**D2 · ¿Cuándo está «realmente a la vista»?** → Panel visible, app activa, abanico cerrado, sin hojas ni guías encima y con Primeros pasos terminado; tras un segundo así, sale y se cuenta.
Por qué: el acuerdo del 19-nov dice que con Primeros pasos a medias nada enseña consejos. Descartado: contarla al montar la vista, que la gastaría sin que nadie la viera.

**D3 · ¿Se va sola?** → No: se queda hasta tocarla o tocar la mascota. Si la app se cierra antes, cuenta como vista.
Por qué: así lo pide el encargo («se descarta al tocar…»). Descartado: un temporizador.

**D4 · ¿Hasta dónde se puede mover la pestaña?** → Desde debajo de la barra de arriba hasta su sitio de siempre, encima del «+».
Por qué: más abajo su zona de toque pisaría la del «+», que no se toca. Descartado: dejarla bajar y estrechar el toque a menos de 44 pt.

**D5 · ¿Cómo se guarda la altura?** → Como parte del alto de la ventana, recortada al pintar. Soltarla abajo del todo borra la altura guardada.
Por qué: queda en el mismo punto de la pantalla en todas las páginas y vuelve a su sitio al desgirar. Descartado: guardar puntos.

**D6 · ¿Y las pruebas de interfaz que ya existen?** → Bajo `-uitest` la burbuja se calla, salvo con `-uitest-mascota-burbuja`, como las demás guías.
Por qué: si no, taparía lo que buscan otras pruebas. Descartado: que cada prueba la cierre.
