Yala
# Auditar todas las vistas y flujos de Yala con «Solo gastos» activo y el hero vacío de Estadísticas (informe, sin cambios)
---
toca: docs/analisis/auditoria-solo-gastos-2-4, tickets/backlog/2026-12-02-auditoria-solo-gastos-2-4.md
esfuerzo: high
cierre: propuesta-visual
---

## Contexto
Jürgen quiere, para 2.4, una auditoría de cómo se comporta CADA vista y CADA flujo de Yala con el modo «Solo gastos» activo. Dos ejemplos que él ya vio:
- **Editar cuenta** (captura en `~/Claude/entregas/2026-12-02-auditoria-solo-gastos-2-4/editar-cuenta-con-saldos.png`): con «Solo gastos» activo todavía habla de saldos («Nuevo saldo», «Ajustar por registro», signo positivo o negativo, «Sumar en Tu dinero hoy»). En ese modo no debería hablar de saldos; quizá sí de «gastos hasta hoy» o algo parecido.
- **Estadísticas**: cree que el hero sale vacío en todas sus vistas (resumen, tendencias, distribución, etc.) con «Solo gastos».
Ya existe una auditoría del modo hecha en 2.2 (card «Auditoría del modo Solo gastos: qué enseña y qué esconde cada pantalla», y los tickets en `tickets/done` con «solo-gastos»); léela primero y parte de ella, porque esta vez interesa lo que quedó, lo que se rompió después y lo nuevo de 2.3 (Primeros pasos, grupos, presupuestos en el Panel, Registros favoritos, Yala IA, Bandeja).

## Qué se pide
1. Con el modo activo en el simulador (usa el scheme Yala Dev y datos de prueba con cuentas, registros, presupuestos, grupos y planificados), recorre todas las pestañas y pantallas y todos los flujos de entrada: Panel, Registros, Presupuestos, Estadísticas (cada vista y subpestaña), Grupos, Cuentas y su edición, Planificados, Bandeja, Yala IA y sus borradores, Ajustes, onboarding y Primeros pasos, widgets, notificaciones y Live Activities si existen, exportar e importar, y compartir.
2. Para cada pantalla anota con captura qué muestra de más (saldos, ingresos, balance, ahorro, «Tu dinero hoy», signo positivo o negativo, textos que hablan de ingresos) y qué esconde de menos o deja vacío (como el hero de Estadísticas), y qué debería decir en ese modo, con texto propuesto en español neutro.
3. Investiga la causa del hero vacío en Estadísticas: qué lo deja sin contenido en cada vista y qué lo arregla, con el archivo y la línea.
4. Propón cómo se llama y qué enseña «gastos hasta hoy» (o la alternativa que recomiendes) en Editar cuenta y en las demás pantallas con saldos, y si el ajuste de saldo de una cuenta tiene sentido en este modo.
5. Ordena los hallazgos por gravedad (rompe algo, confunde, cosmético) y agrúpalos en lotes de 3 a 5 que quepan en una sola sesión, para que Jürgen elija cuáles entran.

## Qué NO hay que tocar
- Nada de código, pruebas ni recursos queda cambiado en el PR. Solo se escribe en `docs/analisis/auditoria-solo-gastos-2-4/` y en el ticket indicado en `toca:`.
- No se cambia CloudKit ni `.ckdb`; no se sube a TestFlight.
- Sin firma de IA en commits ni PR.
- Para el simulador, no uses el iPhone 14 salvo que algo solo se pueda ver en teléfono real.

## Cómo se sabe que está bien
- Un artifact visual de Claude (no Markdown ni PDF): una galería por pantalla con captura, qué sobra o falta y el texto propuesto; el veredicto arriba con el conteo por gravedad; los lotes propuestos al final. Tablas compactas, poca letra por celda, legible en el celular.
- El cierre enlaza el artifact y deja una card por lote propuesto en 2.4, sin implementar.
- Cierre propuesta-visual: queda esperando la elección de Jürgen y no mergea cambios de la app.

## Paso 0 — decisiones (resueltas en semi, sin consulta: ninguna era vital)

- **Corrección de Jürgen 08:55**: el hero de Estadísticas solo queda vacío SIN gastos en el período. Se verifica cada vista con y sin gastos; propuesta base «Sin gastos aún».
- **Datos**: simulador iPhone 17 Pro de la Max, Yala Dev (Debug-Dev). Con gastos: `-uitest -uitest-reset -uitest-seed grupos -uitest-expenses-only -uitest-pro -uitest-skip-onboarding` (cuentas, etiquetas, presupuestos, planificados, borradores de Bandeja, grupos). Sin gastos: perfil `sin-registros` con el mismo modo.
- **Realismo**: la semilla trae ingresos y saldos iniciales; alguien que activa el modo después de usar Yala los tiene igual. Se anota cuándo un hallazgo depende de eso.
- **iPhone 14**: no se usa (el encargo lo pide salvo lo que solo se vea en teléfono real). Widgets y notificaciones se miden en el simulador o por código.
- **Entrega**: artifact visual con selector sí / no / después por lote en su db; carpeta `docs/analisis/auditoria-solo-gastos-2-4/` con el informe y capturas; ticket en `tickets/backlog/`. Una card por lote en 2.4 (backlog, sin implementar). La card de la auditoría pasa a «espera decisión» para Jürgen.
- **Sin código**: nada fuera de `toca:`; PR solo de docs, que el gate trata como sin compilar.
