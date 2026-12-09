Yala
# Quitar saldos e ingresos del widget Saldo, Yala IA, Grupos y aviso de Exportar con «Solo gastos»
---
toca: YalaWidgets/Widgets/BalanceWidget.swift, Yala/Services/Chat/FullFinancialContextBuilder.swift, Yala/Services/ChatAssistantService.swift, Yala/Utils/TransactionsExportService.swift, YalaTests/SoloGastosFuera
esfuerzo: high
cierre: cierra-sola
---

## Contexto
Jürgen revisó la auditoría 2.4 del modo «Solo gastos» (2-dic) y aprobó TODOS los lotes con las opciones recomendadas. El informe con las causas, el archivo y la línea de cada hallazgo y las capturas está en el PR de la auditoría (rama `encargo/2026-12-02-auditoria-solo-gastos-2-4`): léelo con `git show origin/encargo/2026-12-02-auditoria-solo-gastos-2-4:docs/analisis/auditoria-solo-gastos-2-4/informe.md` (y las capturas en la misma carpeta de esa rama). El artifact visual está en https://claude.ai/artifact/8vER2ZoVYuDNU8rhESQ9Pe. Cuando una propuesta del informe tenga opciones, toma la marcada como recomendada; si no hay marca, la primera propuesta. Lo que el informe dice que es «inferido» (sin probar en pantalla), mídelo antes de cambiar nada.
Versión de trabajo: **2.3.1** (decisión de Jürgen, 2-dic: 2.3.1 sale primero y se integra en la rama `2.3.1`, creada desde el tag `v2.3`; al publicar se mergea a `2.4`). Parte de `origin/2.3.1` y abre el PR con destino `2.3.1`. NADA entra en `2.3` ni en `1.0` (Apple aún revisa 2.3). Antes de mergear, el PR debe pasar tests y coverage-index; si el ruleset de `2.3.1` todavía no existe (lo prepara el lote de ramas y CI), verifica tú esos dos checks a mano antes de mergear y no actives auto-merge sin ellos. Orden y criterio: `docs/roadmap/2.4/README.md` en `origin/2.4`.
Cards del lote: «Solo gastos · Lote D: widget Saldo, Yala IA, Grupos y Exportar».

## Qué se pide (Lote D del informe: R5, C6, C7 y K5)
1. Widget «Saldo»: con el modo, que enseñe «Gastado» del período (como el widget de flujo desde 2.2); si no se puede bien, que no salga en la galería con el modo.
2. Yala IA: decirle al modelo que la persona usa «Solo gastos» y no mandarle ingresos ni saldos en el contexto del chat. Mídelo con una pregunta real antes y después, y deja el resultado en el cierre.
3. Grupos: mide qué ve la persona con el modo tras cobrar una deuda (se crea un ingreso en la cuenta); si habla de ingresos o saldos, corrígelo; si no, deja anotado por qué está bien.
4. Exportar: añadir el aviso «Incluye también los ingresos que no ves en Solo gastos» (el archivo no cambia).
5. Con el modo desactivado nada cambia.

## Cómo trabajar
- Pruébate sola al máximo, como en /barrido-qa: simulador, tests y capturas antes y después (`capturas/antes.png` y `capturas/despues.png` en el worktree, y lista esas rutas en el cierre). Puedes usar un segundo simulador si hace falta o el iPhone 14 por Device MCP (con su candado; si está ocupado, sigue con otra cosa o el simulador). Solo pasa a «in qa» a nombre de Jürgen lo que sí o sí necesita un iPhone real, con un guion corto; lo demás va a done con evidencia.
- Presupuesto de pruebas de interfaz: corre solo las pruebas que toca el cambio y la suite completa una sola vez al final; si una falla 2 veces por timeout, anótala como inestable y sigue; tope de 30 min en pruebas de interfaz; ninguna espera de más de 3 min sin escribir avance; antes de compilar mira la carga de la máquina.
- Textos nuevos en español neutro latinoamericano, con todas las localizaciones que ya tenga la app.
- Cada cambio con su test que fije el comportamiento en el modo «Solo gastos» y que el modo normal no cambia.
- Las cards del lote ya existen: enlázalas y mueve su estado con `tablero`; cualquier ticket nuevo lleva su card. Sin firma de IA en commits ni PR.
- Los archivos `.ckdb` de CloudKit sin commitear de ~/Yala no se tocan.

## Cierre
Cierra sola con /cerrar-total cuando el trabajo esté completo. Si aparece una decisión vital, déjala como card «Espera decisión» a nombre de Jürgen según el modo de la sesión.

## Paso 0 — decisiones (resueltas en autónomo, bypass)

1. **Widget «Saldo» (R5): se queda en la galería y enseña «Gastado».** Con el modo, la entrada sale del mismo cálculo que el widget «Gastos» (gasto del período, curva acumulada, «S/ X al día»); el nombre y la descripción de la galería también cambian. Sacarlo de la galería no hacía falta: se puede hacer bien. Modo normal idéntico al píxel.
2. **Yala IA (C6): el contexto pierde ingresos y saldos en el JSON, no con ceros.** Un `0` en `income` diría «no ganaste nada»; sin la clave, el modelo no lo afirma. Se quitan `balances`, `income_categories`, los ingresos, saldos y tasa de ahorro de cada período, mes e historial, lo pendiente de cobrar y los pagos programados de ingreso. Los movimientos de ingreso tampoco entran en las estadísticas que se mandan (etiquetas, anomalías). `metadata.expenses_only: true` y una regla del prompt explican el modo. Sin el modo, el JSON y el prompt salen byte a byte iguales.
3. **El modo entra en la clave de la caché de 60 s** del builder: cambiarlo no puede devolver el contexto del otro modo.
4. **Medida C6:** cuatro preguntas reales («¿Cuánto dinero tengo?», «¿Cómo voy este mes?», «¿Cuánto ahorré este mes?», «¿Cuánto gasté este mes en comida?») sobre la semilla `realista`, volcadas con la petición exacta de la app y mandadas a staging con `gateway/scripts/yala-ia-bank.ts`, antes y después.
5. **Grupos (C7): medir primero en el simulador**; solo se corrige si con el modo se ve un ingreso o un saldo tras cobrar.
6. **Exportar (K5): un aviso con el modo**, en las 16 localizaciones; el archivo no cambia.
