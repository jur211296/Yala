---
id: 2026-12-02-xcuitest-esperas-de-60s-tras-escribir-el-monto
status: backlog
priority: medium
area: "qa, xcuitest"
created: 2026-12-02
updated: 2026-12-16
source: "gate del encargo «Fluidez del Panel y del scroll» (2-dic-2026), medido en la Max con iOS 27.2"
---
# XCUITest: tras escribir el monto, la app a veces no avisa de que acabó de animar y cada paso espera 60 s

## Qué pasa

En `TransactionFormDecided02UITests` y otros casos que escriben en el monto de Nuevo registro, XCTest registra a veces
`App animations complete notification not received, will attempt to continue` tras cada gesto, con 60 s de espera.
Un caso de 30 s pasa a durar 330-1.100 s. Si el caso lee el aviso de «Guardado» (30 s con
`-uitest-undo-notice-seconds 30`), el aviso caduca antes de la lectura y el caso cae con «Control: el aviso salió».

## Lo medido (2-dic-2026)

- **No es de la rama.** A/B con los mismos tres casos, dos veces cada uno y el mismo simulador:
  - `origin/2.3.1` en `e723f84533`: 6 esperas; un caso tardó 386 s.
  - Rama de fluidez: 0 esperas.
  - Las dos: 6/6 verdes.
- **No lo cura borrar el simulador.** Tras `simctl erase`, 22 esperas en 25 casos.
- **No es el teclado aparcado.** `HardwareKeyboardLastSeen` estaba ausente.
- **El síntoma arranca en el `typeText` del monto.** El primer «Wait for app to idle» que no vuelve es el de ese gesto.
- **Cambia de caso entre corridas.** `firstRecords_fullScreen` colgó en una corrida y no en la siguiente;
  `oneAccount_isPrefilled`, al revés.

## Plan

1. Reproducir con `-test-iterations 5` en `test_filledForm_asksWithTheX_andWithTheSwipe`. Fue el que más colgó.
2. Durante una espera, `sample` del proceso de la app: ¿hilo principal ocupado, o una animación de Core Animation que
   no termina? Puede ser el cursor, la barra del teclado o el aviso.
3. Si es del sistema: la cuarentena (`qa/cuarentena.json`, con dueño) para los casos que leen el aviso, sin alargar el
   plazo del aviso. El revisor de la checklist dio esa pauta.

## Medido el 16-dic-2026 (lote L26)

Pasó en 1 de 10 repeticiones de `TextosGrandesPanelYRegistroUITests.test_2_montoCHF_textoGrande` (iPhone 17 Pro, iOS
27.2), y el paso 2 del plan queda contestado. Con `sample` del proceso de la app durante una espera: hilo principal
parado en `mach_msg` las 2.368 muestras y 0 % de CPU. La app está quieta; lo que no llega es el aviso de XCTest. La
primera espera fue tras **tocar** el monto, antes de escribir. No es un cuelgue de Yala.

## Visto el 31-dic-2026 (YAL-908, Mini)

En «Dividir una boleta», tras escribir los nombres y tocar «Repartir»: 3 de 5 corridas. Dos en
`DividirBoletaSinGrupoUITests.test_personal_byLines_payerAndImage_andMyShareToInbox`, la segunda con el simulador recién
reiniciado, así que reiniciar no siempre lo quita. Ese caso quedó sin terminar ese día; lo que llegó a comprobar pasó.
