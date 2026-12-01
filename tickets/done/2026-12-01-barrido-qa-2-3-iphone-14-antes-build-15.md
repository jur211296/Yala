---
id: 2026-12-01-barrido-qa-2-3-iphone-14-antes-build-15
status: done
priority: high
area: "qa, dividir-boleta, primeros-pasos, logo-propio, eliminar-cuenta, activacion, compartido, temas"
created: 2026-12-01
updated: 2026-12-01
source: "encargo 2026-12-01-barrido-qa-2-3-iphone-14-antes-build-15"
---

# Barrido de la 2.3 en el iPhone 14 antes de la build 15

Sobre `origin/2.3` del 1-dic 12:37, con Yala Dev en el iPhone 14 por Device MCP contra staging. Detalle:
`docs/qa/barrido-2-3-iphone-14-antes-build-15/lista.md`; lo que queda para Jürgen: `tanda.md`. Las decisiones del
Paso 0 viven en el encargo.

- **Cards a done (6):** Eliminar cuenta en la nube, Primeros pasos al volver a entrar, pellizco del logo propio, «Negro»
  por «Nero», propina a partes iguales y tocar fuera cierra el teclado.
- **Se quedan en qa:** «Dividir una boleta» más clara (falla el reparto) y tres que esperan visto bueno de diseño
  (logos de suscripción, sugerencias de descripción, medio de pago en Yala IA), por orden del bot.
- **Cards de bug nuevas (2.3, cierre autónomo):** reparto «Entre todos» solo a quien nombra la frase (alta), «Solo
  crear mi cuenta» en Grupos gira sin fin (alta), Temas en «Sistema» ilegible con Ajustes abierta (media), aviso de
  total con la propina pedida (baja). El bot encoló el arreglo de las dos altas y la build 15 depende de ellas.

## Pruebas en rojo

### Unitaria entera (`YalaTests`, scheme Yala Dev, iPhone 17 Pro, iOS 27.2)

17.261 pruebas en 2.138 suites, **0 en rojo** (750 s). Log: corrida local del barrido, sin rojos que citar.

### Interfaz

- `ActivarParteConversacionUITests` (lo nuevo desde la build 14 que el teléfono no alcanzó): 2/2 verde.
- Suite entera: la nocturna del 1-dic en CI. Sus rojos (calendario de pagos, Tendencias con una semana, detalle de
  línea, hoja «Otros», tarjeta en flujo de caja, cambiar límite, archivar cuenta, Siri abre la cuenta, textos grandes
  en inglés, monto fijo en USD) están explicados uno por uno en el PR abierto de los rojos de UI de la nocturna: todos
  de las pruebas por el cambio de mes, ninguno de la app. No se repitió aquí (tope de 60 min de interfaz).

### En el iPhone 14

Tres fallos de la app, con su card: reparto «Entre todos», «Solo crear mi cuenta» en Grupos y Temas en «Sistema».
