---
id: 2026-12-03-solo-gastos-lote-d-fuera-de-pantalla
status: qa
priority: high
area: solo-gastos
created: 2026-12-03
updated: 2026-12-03
source: encargo 2026-12-03-solo-gastos-d-fuera-de-pantalla (lote D de la auditoría 2.4: R5, C6, C7 y K5)
card: tablero-solo-gastos-lote-d-widget-saldo-yala-ia-y3k8
qa-status: needs-testing
---

# «Solo gastos» fuera de la pantalla principal: widget, Yala IA, Grupos y Exportar

## Qué cambia para quien usa el modo

- **Widget «Saldo»**: enseña «Gastado» —lo gastado en el período, su curva y «S/ X al día»—, con la misma cifra que
  el widget «Gastos». Sin saldo ni variación. La galería también lo nombra así.
- **Yala IA**: no recibe ingresos, saldos ni ahorro, y sabe que la persona usa el modo. Si le preguntan por el
  saldo, explica que se ve desactivando el modo en Ajustes y contesta con lo gastado.
- **Grupos**: medido tras cobrar una deuda. Ni la Bandeja ni la hoja hablan de ingresos o saldos, así que no
  cambia nada.
- **Exportar**: avisa «Incluye también los ingresos que no ves en Solo gastos». El archivo no cambia.
- Sin el modo, nada cambia.

## Evidencia

- PR #1292. Capturas: `capturas/antes.png` y `despues.png` (widget «Saldo» mediano).
- Pruebas: `YalaTests/SoloGastosFuera` (contexto de Yala IA, cableado del widget y paridad con el widget «Gastos»)
  y `YalaUITests/SoloGastosFuera` (aviso de Exportar y cobro de Grupos, cada uno con su gemelo sin el modo).
- Medida de Yala IA en staging, antes y después: en el cuerpo del PR.

## Device-QA (iPhone 14, Yala Dev de 2.3.1)

1. En Ajustes, activa «Solo gastos».
2. Añade el widget «Saldo» mediano a la pantalla de inicio. Debe decir «Gastado», con la misma cifra que el
   widget «Gastos» del mismo período y «S/ X al día» abajo.
3. Desactiva el modo. El widget vuelve a «Saldo», como siempre (puede tardar un refresco).
4. Con el modo, ve a Perfil → Exportar registros. Bajo el subtítulo sale el aviso de los ingresos.
5. Con el modo, pregunta a Yala IA «¿Cuánto dinero tengo?». Explica el modo y da lo gastado, sin saldo.

## Hallazgos que salieron

- `2026-12-03-volcado-de-yala-ia-deja-devseed-en-standard` (ticket propio).
- Del modelo, sin ticket: antes del cambio, en «¿Cómo voy este mes?» dijo «S/27.50 menos» cuando era más; después
  sale bien. Y una respuesta escribe «sí» en minúscula tras punto.
