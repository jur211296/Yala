Yala
# Lote de guardado y tipo de cambio: etiquetas, intereses de cuotas, importación y pérdida por tipo de cambio
---
card: YAL-785
escrito: 2026-12-27
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
toca: Yala/Models/TransactionItem+TagsCSVMirror.swift, Yala/Models/Tag.swift, Yala/App/Logic/AltaEnCuentaGrande/AltaDeMovimiento.swift, Yala/App/ViewModels/NewTransactionViewModel.swift, Yala/App/Services/InteresCuotas/InteresCuotasService.swift, Yala/Services/ImportFueraDelHilo.swift, Yala/App/Logic/FXPnLLogic.swift, YalaTests/FXPnLLogicTests.swift, YalaTests/LoteGuardadoYTipoDeCambio/, tickets/backlog/2026-12-25-etiqueta-con-miles-congela-el-alta.md, tickets/done/2026-12-25-etiqueta-con-miles-congela-el-alta.md, tickets/done/2026-12-27-lote-guardado-y-tipo-de-cambio.md
---

## Contexto

Escrito el 2026-12-27. Jürgen contestó ese día las decisiones pendientes de 2.4 (t2581u) y ordenó: «Lanza todo con esas decisiones, encólalo y también encóla lo demás que tengas de hallazgos y que tengas listo para lanzar. Armemos una cola larga y al final de todo pongamos un barrido y una subida a test flight» (t2582u).

Lote «Guardado y tipo de cambio», aprobado por Jürgen con t2582u.
1. **Etiqueta con miles de movimientos congela el guardado (~0,5 s).** Ticket `tickets/backlog/2026-12-25-etiqueta-con-miles-congela-el-alta.md`. `setTags(from:)` tarda 473–477 ms con 20.000 movimientos porque carga `Tag.transactions`. Es una relación de muchos a muchos y el espejo `tagIDs` y lo que sube a iCloud dependen de cómo se enlace.
2. **Intereses de una compra en cuotas con cortes ya pasados** se crean con la asignación normal, el camino lento (PR #1719). Sin medir. Ver `Yala/App/Services/InteresCuotas/InteresCuotasService.swift` (`crear`) y el camino rápido de `Yala/App/Logic/AltaEnCuentaGrande/AltaDeMovimiento.swift`.
3. **Edición concurrente durante una importación.** Un cambio hecho en otro dispositivo a la misma cuenta justo durante el guardado de una importación (~1 s con 10.000 filas) todavía se pisaría (PR #1717, `tickets/done/importar-10000-sin-parar-pantalla.md`, `Yala/Services/ImportFueraDelHilo.swift`).
4. **YAL-775 · «Pérdida por tipo de cambio» desaparece del Panel** si parte de los dólares entró por una transferencia desde una cuenta en soles. `FXPnLLogic.summary` salta las transferencias, los lotes no cubren el saldo y `costBasis` devuelve `nil`. Decidido: contar ese paso como una compra de dólares.

## Qué se pide

1. Etiquetas: guardar un movimiento con una etiqueta usada en miles no bloquea el hilo principal más de 50 ms, y la etiqueta queda igual en la app, en iCloud y en la nube. Si lograrlo exige cambiar el esquema de datos o de iCloud, no lo cambies: deja ese punto con lo medido y sigue.
2. Intereses de cuotas: mide primero cuánto tarda hoy con una cuenta grande. Si pesa, pásalos al camino rápido de `AltaDeMovimiento`. Si no pesa, deja la medición en la nota y no cambies nada.
3. Importación: que un cambio ajeno a la misma cuenta que llegue durante el guardado no se pierda. Prueba con el gancho `beforeSave` de `ImportFueraDelHilo`.
4. Tipo de cambio: una transferencia entrante desde una cuenta en otra moneda cuenta como compra de esa moneda, al tipo de cambio de la transferencia. La tarjeta vuelve a salir. Las transferencias entre cuentas de la misma moneda siguen sin contar.
5. Una prueba por punto en `YalaTests/LoteGuardadoYTipoDeCambio/`. Mueve el ticket de etiquetas a `tickets/done/` si quedó resuelto y deja la nota en `tickets/done/2026-12-27-lote-guardado-y-tipo-de-cambio.md`.
6. Al cerrar, cierra también YAL-775 con `tablero cerrar`.

## Qué NO hay que tocar

- No cambies el esquema de SwiftData ni de iCloud.
- No cambies el resto del cálculo de tipo de cambio ni la tarjeta visual.
- No toques `gateway/`, `webapp/` ni `Web/`.
- No toques el borrador #1695 ni `docs/propuestas/postulacion-tienda-chatgpt/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cómo se sabe que está bien

- Medición antes y después de etiquetas e intereses en la nota.
- La prueba de importación conserva el cambio ajeno.
- Con la semilla `minimal` y la transferencia de soles a dólares, la tarjeta de tipo de cambio sale en el Panel.
- Pruebas en verde y YAL-775 cerrada.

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

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un PR?** → Sí, los cuatro puntos. Por qué: cuatro cambios acotados sin esquema. Descartada: partirlo.

**D2 · ¿Dónde vive el enlace rápido de etiquetas?** → En `setTags(from:)` si el movimiento es un alta sin guardar, para que lo
hereden todos los que ya lo llaman. Por qué: es el único escritor permitido. Descartada: un camino solo para el formulario.

**D3 · ¿Con qué se prueba «igual en iCloud»?** → Comparando el historial persistente y las filas en disco del enlace normal
y del rápido: es de lo que exporta CloudKit. Por qué: en el simulador no hay cuenta de iCloud. Descartada: el iPhone 14.

**D4 · ¿Qué tipo de cambio lleva la compra por transferencia?** → Lo que salió de la otra cuenta entre lo que entró.
Por qué: es el cambio que la persona puso; el importe guardado usa la tasa del día. Descartada: la tasa del día.

**D5 · ¿Y la transferencia saliente a otra moneda (vender dólares)?** → No se toca; se apunta como hallazgo. Por qué: lo
decidido habla de la entrante y el encargo pide no cambiar el resto del cálculo.

**D6 · ¿Transferencia entrante sin su otra pata a la vista?** → Sigue como hoy (la divisa no sale). Por qué: sin la otra
pata no se sabe de qué moneda vino. Descartada: suponer que es una compra.
