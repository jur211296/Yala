---
id: importar-10000-sin-parar-pantalla
status: done
priority: medium
area: "import, performance"
created: 2026-12-25
updated: 2026-12-25
card: YAL-102
source: "encargo `2026-12-25-importar-10000-sin-parar-pantalla`; sigue a `import-of-ten-thousand-rows-still-blocks-the-main-thread`"
---

# Importar 10.000 filas sin dejar la pantalla quieta

## Qué cambia para el usuario

Al importar un archivo grande, Yala sigue respondiendo: el botón gira y la pantalla se mueve mientras lee, comprueba y
guarda. Lo que entra es lo mismo que antes, y «Deshacer importación» también. Mientras importa, la hoja no se cierra
arrastrando. Vale para «Importar» en Ajustes, su vista previa y «Importa tu último mes» con un Excel o CSV.

## Medida (simulador iPhone 17 Pro, iOS 27.2, 2026-12-25)

Lo más que la pantalla pasa quieta de un tirón:

| Filas | Vista previa, antes | Vista previa, ahora | Importar, antes | Importar, ahora |
|---|---|---|---|---|
| 3.000 | 616 ms | 12 ms | 886 ms | 33 ms |
| 10.000 | 853 ms | 1 ms | 2.733 ms | 9 ms |
| 3.000 en otra moneda | 270 ms | 1 ms | 1.109 ms | 25 ms |
| 10.000 en otra moneda | 843 ms | 1 ms | 2.956 ms | 24 ms |

En qué se iban los 2,7 s de 10.000 filas: leer el archivo 0,09 s, comprobar las filas 0,7 s, crearlas 0,9 s y guardar 1,2 s.
El total que tarda en importar no baja: 2,8 s (3,6 s si hay que convertir de moneda, antes 2,9 s). Se repite con
`TEST_RUNNER_YALA_MEDIR_YAL102=1` y `YalaTests/ImportarSinPararMedicionTests`.

## Cómo funciona

`ImportFueraDelHilo` hace el import en un contexto propio fuera del hilo principal y guarda una sola vez. Nadie ve nada
hasta ese guardado, así que un fallo no deja nada aunque la nube guarde en medio. Las reglas del import siguen siendo las de
`TransactionCSVImportService`. Solo convertir de moneda vuelve al hilo principal, a tramos cortos.

## Lo que la medición destapó y quedó resuelto

- Si la nube cambiaba la cuenta mientras se importaba, guardar el import devolvía la cuenta a como estaba. Ahora se detecta y
  se repite la pasada con lo último; a la cuarta, avisa «Los cambios no se guardaron. Intenta de nuevo.» sin dejar nada.
- La pantalla no veía los movimientos nuevos de una cuenta que ya había leído. Ahora sí.

## Lo que queda

- **Sin medir en el iPhone 14**: Device MCP agotó sus 15 minutos gratuitos de esa tarde y el teléfono solo se usa con su candado.
- Un cambio ajeno a la misma cuenta que caiga durante el propio guardado (~1 s con 10.000 filas) todavía se pisaría.
- La primera vez que una pantalla recorre los 10.000 movimientos recién importados tarda 0,2 s, igual que antes.
