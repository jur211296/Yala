---
id: 2026-12-01-lote-bugs-barrido-build-15
status: done
priority: high
area: "temas, dividir-boleta, grupos, bienvenida"
created: 2026-12-01
updated: 2026-12-01
card: tablero-temas-al-elegir-sistema-con-el-iphone-en-7y9j, tablero-dividir-una-boleta-la-propina-que-pides-zirl, tablero-grupos-tras-vuelve-a-abrir-yala-en-la-pu-r6pm, tablero-grupos-desde-un-recibo-con-una-sola-pers-z5ap
source: "barrido de la 2.3 en el iPhone 14 antes de la build 15 (1-dic-2026) y decisión C de Jürgen sobre «entre todos» en Grupos"
---

# Lote de bugs del barrido antes de la 2.3 final

Cuatro arreglos para la build 16.

## 1. Temas: «Sistema» con el iPhone en claro deja Ajustes con el texto en blanco

**Qué le pasaba al usuario.** Con el iPhone en claro y Ajustes › Temas abierta en un tema oscuro (Liquid Glass, el de
fábrica, u Oscuro), elegir «Sistema» dejaba el título, «Apariencia», la descripción y los nombres de los temas en blanco
sobre fondo claro. Se arreglaba al cerrar Ajustes.

**Por qué (medido en el simulador, iOS 27.2, con una sonda en la ventana).** Tras «Sistema», la ventana y las pestañas
pasaban a claro y la hoja seguía en oscuro un segundo después, sin ningún `override` puesto. El oscuro venía de los
`traitOverrides` de la presentación de la hoja (`_UIFormSheetPresentationController`): SwiftUI escribe ahí el modo del
tema al presentarla y no lo retira cuando `preferredColorScheme` vuelve a `nil`. El arreglo del 19-nov
(`2026-11-19-cambiar-tema-ajustes-no-se-repinta`) pone el modo en cada controlador presentado, y con un tema explícito
ese `override` gana; con «Sistema» se suelta (`.unspecified`) y la hoja vuelve a heredar el oscuro guardado. Su prueba
abría la hoja en Claro, así que con el aparato en claro ese modo guardado coincidía y no se veía.

**Arreglo.** `ThemeWindowStyle.swift`: con «Sistema», la sonda retira también ese modo de la presentación de cada hoja
abierta (`traitOverrides.remove(UITraitUserInterfaceStyle.self)`).

**Pruebas.** `YalaUITests/LoteBugsBarridoBuild15/TemasSistemaEnClaroUITests` pone el aparato en claro, abre Temas en
Liquid Glass y en Oscuro y elige «Sistema» (y Claro y otra vez «Sistema»); mide los píxeles del título. Sin el arreglo
cae con contraste 0,04 (mutante comprobado); con él, las tres pasan.

## 2. Dividir una boleta: la propina que pides dispara «el recibo dice S/ 175 y las líneas suman S/ 192.50»

**Por qué.** El aviso comparaba el total impreso con todas las líneas, y la propina que la frase pidió la añade la IA
como una línea más. La IA no dice si una propina estaba impresa o la añadió por la frase. En Grupos pasaba lo mismo,
también con el atajo «+ Propina».

**Arreglo.** `ReceiptSplitLogic.readTotal(_:against:)`: si quitar alguna combinación de propinas y servicios (hasta 4)
deja la suma igual al total impreso, no hay aviso; si no, la suma de todas, como antes. Un consumo mal leído sigue
avisando. Lo usan la revisión de Dividir una boleta (`DividirBoletaModel.readLinesTotal`) y la de Grupos.

**Pruebas.** `YalaTests/LoteBugsBarridoBuild15/PropinaPedidaNoAvisaTests` (10 casos, con la boleta del barrido por el
modelo real). Sin el arreglo caen 4.

## 3. Grupos: tras «Vuelve a abrir Yala» se pierden Google preelegido y «Solo crear mi cuenta»

**Por qué.** El proveedor tocado en la vitrina y el camino elegido vivían solo en memoria (`@State` del Welcome y de
`ContentView`). La puerta de Grupos pide reabrir y el arranque retoma la puerta, pero el destino guardado no lleva esos
dos datos.

**Arreglo.** `WelcomeGroupsOrganizerResume` (en `WelcomeGroupsGateView.swift`): el camino se guarda en disco al elegirlo
en la puerta de Grupos de la vitrina (caduca a la hora); la puerta lo usa si el Welcome no lo tiene en memoria, y lo borra
al seguir o al volver.

**Pruebas.** `YalaTests/LoteBugsBarridoBuild15/GruposReabrirConservaElCaminoTests` (lógica y cableado; el mutante que
ignora lo guardado cae). **Verificado en el simulador** con el arranque retomado (destino pendiente y camino guardado por
argumentos de lanzamiento): tras el consentimiento, la hoja lanza Google sola («Yala quiere utilizar accounts.google.com»)
y el camino llega con «Solo crear mi cuenta». Sin el arreglo, la hoja enseñaba los dos botones.

## 4. Grupos «Desde un recibo»: «entre todos» dicho es todo el grupo (opción C de Jürgen)

**Arreglo.** `ReceiptSplitLine.saysEveryone`: la ponen la frase (`@all`, en `ReceiptSplitDraftLogic`) y el «Entre todos»
del menú de la revisión. Una línea de consumo sin asignados y con la marca hace que todo el grupo cuente como comensal:
la paga todo el grupo, y la propina en proporción o a partes iguales también llega a todos. Sin la marca, la regla de los
comensales de siempre. Dividir una boleta no cambia.

**Pruebas.** `YalaTests/LoteBugsBarridoBuild15/EntreTodosEsTodoElGrupoTests` (grupo de 3, «el lomo para Ana y el agua
entre todos»: agua entre las tres, lomo a Ana) y `gruposSigueConLosComensales`, ajustada a la regla nueva. Sin el arreglo
caen 4.

## Falta

- Ver en el iPhone 14 el bug 1 (tema de fábrica, aparato en claro, «Sistema») y el bug 4 con una boleta real de Grupos.
- El rótulo del chip de una línea sin asignar sigue diciendo «Entre todos» aunque reparta entre los que comen (card
  aparte si se quiere distinguir).
