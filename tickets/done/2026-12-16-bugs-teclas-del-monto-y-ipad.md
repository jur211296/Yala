---
id: 2026-12-16-bugs-teclas-del-monto-y-ipad
status: done
priority: high
area: "monto, ipad"
created: 2026-12-16
updated: 2026-12-16
card: YAL-483
source: "Lote de Frank del 16-dic-2026, autorizado por Jürgen a las 10:17: YAL-483, YAL-482, YAL-486 y YAL-484."
---

# Bugs de 2.4: teclas perdidas en el monto, tutoriales y hojas en iPad, y «Buscar» mal leído en «Más»

Cards: [YAL-483](https://linear.app/yala-pe/issue/YAL-483) · [YAL-482](https://linear.app/yala-pe/issue/YAL-482) ·
[YAL-486](https://linear.app/yala-pe/issue/YAL-486) · [YAL-484](https://linear.app/yala-pe/issue/YAL-484).

## Qué cambia para quien usa la app

- **Monto:** si Yala se traba mientras escribes, no se pierde ninguna tecla, y dos ⌫ seguidos borran dos cifras.
- **iPad, Ajustes › Tutoriales:** tocar un tutorial lo abre al lado de la lista.
- **iPad, hojas:** nueve hojas, la del «+» y la de datos de prueba se abren con el tamaño grande del resto. En iPhone y con
  la ventana estrecha, igual que antes.
- **iPad con la ventana estrecha y VoiceOver:** el botón «Más» se lee «Más», no «Buscar».

## Qué se hizo

- **YAL-483.** Eran dos vías, vistas con la pila de llamadas. (1) Al poner la coma de miles, UIKit ejecutaba las teclas en
  cola dentro del cambio y el texto viejo caía encima: `AmountInputHelper.reformatKeepingCaret` vacía la cola antes, parte
  del texto vivo del campo y lo escribe él (`AmountLiveField`). Lo heredan todos los llamadores. (2) SwiftUI reescribía el
  cursor en cada repintado, con el mismo efecto: `selection: $x.onlyWhenRequested` en Nuevo registro y en los dos importes
  de transferencia.
- **YAL-482.** La pila del detalle de Ajustes pasa de `[ProfileDestination]` a `NavigationPath`, como la de iPhone.
- **YAL-486.** `.yalaSheetDetents` en las hojas del encargo, el «+» y la de semillas.
- **YAL-484.** «Más» se monta 50 ms después de que la barra se arme al estrechar (`RootTabLayoutLogic.mountsMoreTab`). Ni el
  orden de las pestañas ni su `.id` cambian.

## Medidas

iPhone 17 Pro simulado, iOS 27.2, una tecla cada 0,15 s con la app congelada 0,25 s de cada 0,30 s:

| | Antes (soles / dólares) | Ahora (soles / dólares) |
|---|---|---|
| «1249.5» | 4/10 · 2/10 | 10/10 · 10/10 |
| dos ⌫ sobre «1,049,500» | 3/10 · 2/10 | 10/10 · 10/10 |
| «1234567.25» | 0/5 · 0/5 | 5/5 · 5/5 |

Guion, sonda y resultados: `~/Claude/entregas/Yala--bugs-teclas-del-monto-y-ipad/medir-monto/`. Capturas: la carpeta
`evidencia/` de al lado. Artifact con el antes y el después: https://claude.ai/artifact/K7FNgevk9bfBHDwKx6wvaT

## Decidido sin consultar

- **La segunda vía del monto queda abierta en otras 20 pantallas**, como pedía el encargo: card aparte, [YAL-517](https://linear.app/yala-pe/issue/YAL-517).
- **No se hizo el punto 2 de la propuesta del ticket del 29-nov** (que ⌫ justo detrás de una coma borre la cifra de delante).
  Se probó y se quitó: con teclado físico no se distingue de suprimir hacia delante y borraba la cifra equivocada.
- **«Cómo pedirle cosas» y la ayuda de Integraciones pierden altura en iPad.** Ya salían a toda altura; el encargo las nombra
  y toman el tamaño común.
- **«Importar» no abre nada en «Aprende Yala»**: dice «Pronto» en iPhone y en iPad. Abren los otros 14.
- **Tope de 30 min de pruebas de interfaz pasado** para correr las clases de Nuevo registro que pidió el revisor del gate.
- Fuera del `toca:`: `TransferAmountInputView`, `RootTabLayoutLogic`, `AdaptiveNavigationUITests` (ya busca el botón «Más»),
  `.claude/rules/swiftui-ds.md` y tres áreas de `qa/coverage/`.

## Encontrado

- **La animación de la pantalla de inicio se queda encendida en 5 de 24 aperturas** (medido en la base, sin este lote): el
  temporizador de `SplashScreenView` sigue vivo con la app abierta. Gasta batería y cuelga XCUITest 60 s por toque.
  [YAL-518](https://linear.app/yala-pe/issue/YAL-518).
