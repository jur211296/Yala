---
id: 2026-12-17-isla-correo-monto-corto-sigue-region
status: done
priority: medium
area: inbox
created: 2026-12-17
updated: 2026-12-18
source: Revisor con checklist del gate del PR de la Live Activity del correo del banco (Parte 2, card YAL-561). Ítem widget-cuenta-con-las-funciones-de-la-app.
---
# El monto de la isla del correo del banco sigue la región del iPhone

En un iPhone con región Alemania o España, la isla de un gasto del correo enseña «1,255» donde la de Apple Pay enseña
«1.255» (1 254,90 EUR), y «954.50» donde Apple Pay enseña «954,50». En de_DE, «1,255» se lee como un euro con algo.

## Por qué pasa

El monto corto de la isla (`compacto`) de la tarjeta del correo lo arma el servidor (Parte 1,
`gateway/src/mail/liveactivityCorreo/contrato.ts`, copia de `LiveActivities24Logica.montoCompacto`) con
`Intl.NumberFormat("en-US")` fijo. La app lo formatea con `Locale.current` (`LiveActivities24Logica.swift`).
La plantilla que manda la app (`LiveActivities24Correo.cuerpoDeInicio`) lleva `monedaPrincipal`, pero ningún locale.
La cifra grande (`formatNoticeAmount`) ya salía en en-US en el aviso de antes.

## Arreglo propuesto

1. La plantilla lleva el locale de los números (`Locale.current.identifier`), y la firma de `registrarInicio` lo
   incluye para que un cambio de región vuelva a registrar.
2. El servidor formatea con `Intl.NumberFormat(locale)` el monto corto (`montoCompacto`) y la cifra grande
   (`formatNoticeAmount`); sin locale, en-US como hoy. Si solo cambia uno, la tarjeta dice «€ 1,254.90» y la isla «1.255».
3. Prueba de paridad en los dos lados con los casos de `LiveActivities24IdentidadTextosTests`
   (es_ES 1254.90 → «1.255», de_DE 954.5 → «954,50»).
4. Menor: sin moneda, el servidor enseña el número solo y la app no arma el corto; igualarlos.

El orden es libre: `parsePlantilla` ignora las claves que no conoce, así que la app puede mandar el locale antes del
despliegue sin romper el registro (verificado por el revisor en `contrato.ts:46-62`). Conviene que la app lo mande
en su build siguiente aunque el servidor aún no lo lea. En la Parte 2 no se hizo: el encargo no dejaba tocar el
gateway, y la parte de la app habría pedido recompilar y repetir las pruebas.

## Hecho (2026-12-18, YAL-600)

Hecho en el lote `2026-12-18-lote-ios-avisos-isla-y-limite-tarjeta` (ver su ticket en `tickets/done/`). La app manda
`localeNumeros` y el gateway formatea con él la cifra y el monto corto. **Corrección medida:** es_ES con 1 254,90 da
«1255», no «1.255»: CLDR no agrupa en español los números de cuatro cifras, igual en Apple que en ICU. El punto 4 (sin
moneda) quedó así: la isla enseña la cifra entera, como Apple Pay cuando no sabe la moneda. Falta el despliegue del
gateway (Dan).
