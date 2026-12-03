Yala
# Quitar los saldos de crear y editar cuenta con «Solo gastos» y enseñar «Gastado hasta hoy»
---
toca: Yala/App/Views/Accounts/AccountFormView.swift, Yala/App/Views/Accounts/AsistenteCuenta/AsistenteCuentaLogica.swift, Yala/Resources/en.lproj/AsistenteCuenta.strings, Yala/App/Views/Panel/CashFlowWidget.swift, YalaTests/SoloGastosCuentas
esfuerzo: high
cierre: cierra-sola
---

## Contexto
Jürgen revisó la auditoría 2.4 del modo «Solo gastos» (2-dic) y aprobó TODOS los lotes con las opciones recomendadas. El informe con las causas, el archivo y la línea de cada hallazgo y las capturas está en el PR de la auditoría (rama `encargo/2026-12-02-auditoria-solo-gastos-2-4`): léelo con `git show origin/encargo/2026-12-02-auditoria-solo-gastos-2-4:docs/analisis/auditoria-solo-gastos-2-4/informe.md` (y las capturas en la misma carpeta de esa rama). El artifact visual está en https://claude.ai/artifact/8vER2ZoVYuDNU8rhESQ9Pe. Cuando una propuesta del informe tenga opciones, toma la marcada como recomendada; si no hay marca, la primera propuesta. Lo que el informe dice que es «inferido» (sin probar en pantalla), mídelo antes de cambiar nada.
Versión de trabajo: **2.3.1** (decisión de Jürgen, 2-dic: 2.3.1 sale primero y se integra en la rama `2.3.1`, creada desde el tag `v2.3`; al publicar se mergea a `2.4`). Parte de `origin/2.3.1` y abre el PR con destino `2.3.1`. NADA entra en `2.3` ni en `1.0` (Apple aún revisa 2.3). Antes de mergear, el PR debe pasar tests y coverage-index; si el ruleset de `2.3.1` todavía no existe (lo prepara el lote de ramas y CI), verifica tú esos dos checks a mano antes de mergear y no actives auto-merge sin ellos. Orden y criterio: `docs/roadmap/2.4/README.md` en `origin/2.4`.
Cards del lote: «Solo gastos · Lote A: cuentas sin saldos (Editar y Nueva cuenta)».

## Qué se pide (Lote A del informe: R3, R4, K3 y C4)
1. Editar cuenta con el modo activo: fuera «Ajuste», «Ajustar por registro», «Nuevo saldo», el signo Positivo/Negativo y «Sumar en Tu dinero hoy». En su lugar, «Gastado hasta hoy» de solo lectura y «Agregar un gasto que faltó».
2. Nueva cuenta con el modo: el asistente pasa a 4 pasos, sin el paso de saldo ni «Saldo · Saldo de hoy» en el resumen; el formulario sin «Saldo inicial» (la cuenta nace en 0); «Crea tu primera cuenta» lleva a ese asistente.
3. Texto de moneda del paso 2: «Es la moneda en la que anotas sus gastos.»
4. Hoja de la cuenta en el Panel y sección de Tendencias: título «Gasto por día» y la barra de gastos entera (investiga por qué hoy se pinta a ~20 %).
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

## Paso 0

Decidido sin consultar (nocturno, defaults del informe):

- **Base y destino:** `origin/2.3.1` (el worktree nació en `2.3`; se movió con `reset --keep`). PR contra `2.3.1`.
- **Editar cuenta con «Solo gastos»:** fuera «Ajuste», «Nuevo saldo», el signo y «Sumar en Tu dinero hoy». En su lugar
  la sección «Gastado hasta hoy» (solo lectura) con la regla de lo gastado de la tarjeta de cuenta del Panel
  (`AccountSpendingLogic`: sin ajustes ni transferencias, una devolución resta), hasta el final de hoy (`TodayCutoff`).
  Debajo «Desde el <primer gasto> · Este mes: <monto>» y el botón «Agregar un gasto que faltó», que abre Nuevo registro
  con la cuenta puesta. Sin gastos: la cifra en 0 y sin la línea de debajo.
- **Tarjeta con varias divisas en el modo:** tampoco se enseñan el selector por divisa ni el saldo inicial de cada línea
  (es otro saldo).
- **Nueva cuenta con el modo:** asistente sin la pregunta de saldo (4 pasos en cuentas; en tarjeta, una menos) y
  resumen sin su fila; formulario sin «Saldo inicial» ni signo: la cuenta nace en 0 y «Guardar» no pide saldo; «Más
  opciones» sin «Sumar en Tu dinero hoy».
- **Texto de moneda (paso 2), solo en el modo:** «Es la moneda en la que anotas sus gastos.» también en tarjeta.
- **Hoja de la cuenta y Tendencias, solo en el modo:** el título sigue la agrupación de la gráfica («Gasto por día»,
  «por semana», «por mes», «por año»): «por día» sobre barras por mes sería falso. La barra de gastos se escala solo
  contra lo gastado (antes, contra el mayor entre ingresos ocultos y gastos).
- **Textos nuevos** en `AsistenteCuenta.strings` (la tabla del encargo), 16 idiomas.
- **Fuera:** «Crea tu primera cuenta» de Estadísticas y Registros abre el formulario, no el asistente (ya sin saldo con
  este cambio); el aviso de cambio de divisa que nombra el saldo.
