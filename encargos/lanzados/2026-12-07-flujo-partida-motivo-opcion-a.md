Yala
# Flujo de caja: en el detalle del mes, la fila de la partida nombra su motivo en vez de «Ajustes de saldo» (opción A)
---
toca: Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift, Yala/App/Views/Reports/CashFlow/DetalleMes/, Yala/App/Views/Reports/CashFlow/CashFlowTableView.swift, Yala/App/Logic/FlujoMotorMes/FlujoPartidaDeSaldo.swift, Yala/Resources/, Yala/Utils/L10n.swift, YalaTests/FlujoPartidaMotivo231/, YalaUITests/FlujoPartidaMotivo231/, tickets/backlog/2026-12-06-flujo-partida-motivo-opcion-a.md, tickets/done/
esfuerzo: medium
cierre: cierra-sola
depende: Yala/web-y-textos-2-3-1
---

Decisión de Jürgen (6-dic, 23:19 Lima): para la card «Flujo de caja: elegir cómo se enseña la partida del mes», eligió la **opción A**, la recomendada en el artifact https://claude.ai/artifact/3xw5Qz2fgr3G655FANBHCH. En el detalle del mes, la fila deja de decir «Ajustes de saldo» y nombra su motivo.

## Contexto
- La lógica ya está en 2.3.1 por el PR #1358: `CashFlowMonth.balanceAdjustment` (`CashFlowProjectionCalculator.swift`) es una `FlujoPartidaDeSaldo.Partida` con `ajustes`, `transferencias`, `grupos` y `tipoDeCambio`, y `motivos` dice cuáles tienen monto. `total` cuadra con el saldo acumulado del mes.
- Hoy la pantalla sigue mostrando la fila con el texto genérico «Ajustes de saldo» (`subcategory.balanceAdjustment`).
- Los cuatro motivos, en lenguaje de usuario: tipo de cambio; ajustes de saldo; transferencias con una cuenta que no suma en el Flujo; la parte de un gasto de grupo que no es tuya. Toma el texto exacto de las maquetas del artifact.
- Esta sesión espera en la cola a que cierre `Yala/web-y-textos-2-3-1`, que también toca `Yala/Resources/` y `Yala/Utils/L10n.swift`. Arranca sobre `origin/2.3.1` y, si su PR sigue en CI, aplica la regla del gate de abajo.

## Qué se pide
1. **La vista**: en el detalle del mes (`CashFlowMonthDetailView` y `DetalleMes/`), la fila de la partida nombra su motivo. Si la tabla del Flujo (`CashFlowTableView`) enseña el mismo rótulo, que diga lo mismo. Cambia solo la presentación: la lógica de #1358 no se toca, salvo un accesor de presentación en `FlujoPartidaDeSaldo` si hace falta (por ejemplo, el motivo principal o el orden).
2. **Varios motivos en un mes**: decide tú la mejor práctica dentro de la opción A (por ejemplo, nombrar el motivo de mayor monto y «y N más», o una fila por motivo si cabe sin ruido) y anótala en «Decidido sin consultar» con el porqué. El total del mes tiene que seguir cuadrando en cualquier caso.
3. **Textos**: claves nuevas para los cuatro motivos (y lo del punto 2), con traducción a los 10 idiomas y sus variantes: los 16 `Localizable.strings` (de, en, en-GB, es, es-419, es-AR, es-ES, fr, it, ja, nl, pl, pt, pt-BR, pt-PT, zh-Hans), en el tono de la app y en español neutro, y sus accesores en `L10n.swift`. No borres `subcategory.balanceAdjustment`, que se usa en otros lados. La paridad de localización queda en verde.
4. **Tests** en `YalaTests/FlujoPartidaMotivo231/`: qué texto sale con cada motivo solo, con varios, y que el total no cambia. Si un flujo de interfaz merece fijarse, en `YalaUITests/FlujoPartidaMotivo231/`.
5. **Capturas antes y después** del detalle del mes con cada motivo y con varios, en un iPhone pequeño y en uno grande, en español y en otro idioma, y con el texto de accesibilidad más grande.
6. Deja la card `tablero-flujo-de-caja-elegir-como-se-ensena-la-p-dfk2` en done con comentario y capturas.

Presupuesto de pruebas de interfaz:
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de
  bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma
  máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

## Máquina y dispositivos
- Mini. Tienes permiso para un segundo simulador solo si la carga y el disco lo permiten (tope 2 en la Mini; por defecto, uno). Tienes permiso para el iPhone 14 por DeviceMCP solo con Yala Dev y cuentas de staging, si una captura lo necesita; no abras ni actualices el TestFlight (eso es de la sesión de verificación del logo).

## DATOS REALES SIN RASTRO (regla de Jürgen, obligatoria en el iPhone 14)
El iPhone 14 de QA tiene la cuenta REAL de Google de Jürgen, con sus datos reales en la nube.
- No modifiques ni borres ningún dato existente: registros, cuentas, presupuestos, pagos, categorías, ajustes.
- Datos de prueba solo si hace falta, siempre con el texto `PRUEBA-` al inicio. Antes de cerrar los borras todos y compruebas que no quedó ninguno. La lista de lo creado y borrado va en el cierre.
- Nunca crees nada en Compartido ni en grupos.
- Nunca cierres sesión, fuerces restaurar, desinstales ni reinstales el TestFlight.
- En Yala Dev nunca entres con la cuenta de Jürgen; usa las cuentas de prueba de staging (`test@yala-app.pe`).
- El teléfono personal de Jürgen («iPhone de Jurgen», 18 Pro Max) no se usa nunca.
- Candado del iPhone 14: `python3 ~/.claude/hooks/candado_dispositivo.py estado`. Si está ocupado, sigue con otra cosa o con el simulador; no reintentes en bucle.

## Qué NO hay que tocar
- Solo lo de `toca:`. Nada del cálculo del Flujo (`CashFlowProjectionCalculator`, `CashFlowCalculator`), ni del Panel ni de la web.

## Cómo se sabe que está bien
- En el detalle del mes, la fila dice su motivo (o motivos según el punto 2) en los 16 idiomas, y el total del mes no cambia.
- Tests en verde en su subcarpeta, paridad de localización en verde, capturas antes y después.
- Un PR contra 2.3.1 en auto-merge con solo lo de `toca:`; cierra sin esperar el CI.

## Cómo trabajar (común a los lotes de cierre de 2.3.1)
- Base y PR a `2.3.1`. Trabaja en tu worktree; no hagas checkout en ~/Yala ni toques sus `.ckdb` sin commitear.
- Pipeline serial: limpiar (simuladores muertos, DerivedData de sesiones cerradas y cachés de XcodeBuildMCP de worktrees que ya no existen) → build con `xcodebuild -jobs 2` sin simulador encendido → encender → probar → apagar y borrar los datos del simulador. Antes de compilar mira la carga: si otra sesión compila en la misma máquina, espera en tramos cortos con aviso.
- DerivedData y cachés: al arrancar y al cerrar borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar. No toques los de una sesión viva. Si el borrado falla, dilo en el cierre.
- Gate después del CI del PR anterior: justo antes del gate mira si el PR anterior a 2.3.1 sigue en CI. Si sigue, espera a que entre y rebasa una sola vez, con el simulador apagado. Si 2.3.1 no se movió, sigue de frente. Si ese CI falla, no esperes: rebasa con lo que haya y sigue. El build y el simulador van después de ese rebase, una sola vez.
- Tests nuevos en la subcarpeta propia que dice `toca:`. Cada ticket nuevo es un archivo en `tickets/backlog/` con su nombre, y cada ticket nuevo lleva card en el tablero (crea la card o enlaza la que ya exista; `tablero listar --proyecto Yala --version 2.3.1`).
- Toma el turno de merge con `turno_merge.py`. Commits y PR sin firma de IA. Deja el PR en auto-merge y cierra sin esperar el CI. Nunca «mergea si está verde».
- No te saltes pasos ni inventes accesos o credenciales: si te falta algo, `preguntar-bot`.
- Ningún despliegue desde la sesión (servidor, Supabase, CloudKit, Worker, Sentry, App Store Connect, Vercel). Si un arreglo necesita uno, deja en el cierre una línea «Despliegue para Dan: …» con el comando exacto, y el código que lo necesita queda detrás de lo que ya hay, sin romper nada si no se despliega.
- Entrega: artifact visual de Claude (no Markdown, PDF ni texto plano), con antes y después de cada punto, capturas cuando se ve, y lo que queda para Jürgen. Capturas en `capturas/` del worktree (`antes.png`, `despues.png`) con sus rutas en el resumen.

## Cierre
Cierra sola con `/cerrar-total`. El cierre incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (con motivo, o «Nada»), y por cada card del lote: hecha, o qué falta y por qué. Al cerrar, apaga y limpia los simuladores que usaste.

## Paso 0 — decisiones (resueltas en semi, sin consultar: menores y reversibles)

1. **Dónde está el rótulo de verdad (medido).** La fila no usa `subcategory.balanceAdjustment` sino `flujoDetalleMes.adjustment` (tabla `FlujoDetalleMes.strings`, `FlujoDetalleMesHistoriaView`). La tabla del Flujo (`CashFlowTableView`) no enseña ese rótulo: no se toca.
2. **Varios motivos.** Lo fija la maqueta A del artifact: con un motivo, la fila lleva su nombre; con dos o más, «Otros movimientos del saldo» y al tocarla se abre el reparto debajo (un renglón por motivo, de mayor a menor peso). La cifra de la fila es siempre el total de la partida: la suma del mes no cambia. Con un solo motivo la fila no se toca (no hay nada que abrir).
3. **Sin desglose** (partida `nil` o ningún motivo visible): sigue «Ajustes de saldo», como hoy.
4. **Textos en tabla propia** `FlujoPartidaMotivo.strings` (16 idiomas) con su accesor `L10n.FlujoPartidaMotivo` en `DetalleMes/`, como `L10n.FlujoDetalleMes`. Motivo: la prueba de la tabla del detalle cuenta sus claves exactas (fuera de `toca:`), y así no se toca `Localizable.strings` ni `L10n.swift`, que el PR de textos de 2.3.1 tiene en vuelo.
5. **`FlujoPartidaDeSaldo` no se toca**: el orden del reparto vive en la lógica de la vista.
6. **Capturas** con la semilla realista (diciembre: un motivo, tipo de cambio; meses pasados: tipo de cambio + transferencias). Ajustes y grupos solos, por prueba unitaria.
