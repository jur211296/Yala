---
id: 2026-12-01-video-en-us-y-textos-pt-pt
status: done
priority: medium
area: "l10n, marketing"
created: 2026-12-01
updated: 2026-12-01
card: tablero-vista-previa-2-3-en-us-y-pt-pt-rehechas-v16x
source: "pedido de Jürgen en el chat de Lola, 1-dic-2026 06:07"
---

# Vídeo de vista previa en-US con los gastos en inglés y textos de pt-PT corregidos

La vista previa 2.3 en inglés de EE. UU. enseñaba los dos gastos de ejemplo que apunta la IA en español
(«Almuerzo equipo», «Taxi aeropuerto»). Y la app en portugués de Portugal decía «Táxis & apps de transporte»,
el texto de Brasil, y mezclaba el verbo de Brasil («registrar», «registradas») con el de Portugal («registar»).

## Hecho cuando

- Los vídeos en-US (iPhone 886×1920, iPad 1200×1600) muestran «Team lunch» y «Airport taxi», con el mismo
  monto y categoría, sin texto en español ni cortes.
- pt-PT dice «Táxis & TVDE» y usa «registar» en todas las cadenas visibles de `Localizable.strings`.

## Resolución (2026-12-01)

**Vídeo.** Solo se re-grabó la escena «tu IA anota y apruebas»: las otras tres ya estaban en inglés. La app sigue
sembrando esos dos borradores en español (`DevSeedDrafts`, los XCUITest los buscan por ese texto), así que se
traducen en la base de datos del simulador antes de grabar, sin tocar el código. Los tramos se re-midieron con la
misma duración de salida: el vídeo sigue en 29,2 s. La escena de pt-PT se rehízo igual, con «Táxis & TVDE».

**pt-PT.** Cambio de la app, no de la ficha (la ficha pt-PT ya decía «registar»). En `Localizable.strings`:
`subcategory.rideshare` pasa a «Táxis & TVDE» (TVDE es como se llama en Portugal a Uber o Bolt), y diez cadenas
pasan de «registrar/registre/registradas/registrei» a «registar/regista/registadas/registei». El sustantivo ya era
«registo» en todas las cadenas visibles: las 34 líneas con «registro» eran comentarios en español. Ninguna prueba
depende de los textos viejos. Los usuarios que ya tienen la subcategoría conservan su nombre guardado
(`qa/l10n-review/claves-protegidas.txt`).

## Queda fuera

- `pt-PT.lproj/FlujoDetalleLinea.strings` dice «Ainda não há meses com registros para calculá-lo»: fuera de los
  ficheros del encargo. Corrección: «registos».
- Otras subcategorías de pt-PT siguen con vocabulario de Brasil («Roupas & calçados», «Manutenção & reparos»,
  «Shows & eventos», «Hobbies & games»).
