---
id: maquetas-hero-de-cada-vista
status: done
priority: medium
area: "design, panel, statistics"
created: 2026-12-25
updated: 2026-12-25
card: YAL-24
source: "encargo 2026-12-25-maquetas-hero-de-cada-vista"
---

# Tres propuestas para la cifra grande de cada vista

Propuesta visual, sin cambios en la app. Jürgen elige en el artifact y con eso se escribe el encargo de implementación.

Artifact: https://claude.ai/artifact/CVT2tvxPjqjEmunKy2gWJz (privado: la organización no permite compartirlo con enlace)

## Qué se propone

| Vista | Hoy | A · Fija e igual | B · Tocar la cifra | C · Elegirla una vez |
|---|---|---|---|---|
| Panel | «Tu saldo hoy» | «Tu saldo hoy» | Saldo → dinero → te queda | La elegida; de fábrica, saldo |
| Estadísticas | «Tu dinero hoy» | «Tu saldo hoy» | Igual, y recuerda la suya | La misma que en el Panel |
| Tendencias | «Tu dinero hoy» | «Tu saldo hoy» | Igual, y recuerda la suya | La misma que en el Panel |

Recomendación: C, con «Tu saldo hoy» de fábrica. En C el nombre de la cifra es un menú, y la opción está también en «Configurar Panel». A es C sin el menú.

El problema de hoy, medido en las capturas: con los mismos datos el Panel dice 120,002.72 y Estadísticas 121,287.02, y en Tendencias las dos cifras salen en la misma pantalla (cabecera y gráfica).

## Lo que hay que resolver al implementar

- **A y C deshacen la decisión del 20-nov-2026** de enseñar «Tu dinero hoy» en Estadísticas. B y C traen de vuelta «Te queda», que ese día se quitó, solo si la persona lo elige.
- **Distribución y Registros comparten cabecera con Estadísticas** (`StatsHeroView`): cambian también.
- **Texto para «Te queda» negativo.** La nota de salud ya usa «Te pasaste por».
- **El «?» explica solo saldo y dinero**: falta «Te queda».
- **La explicación de cada cifra no sale en el menú de C** con un `Picker` en línea; hay que montarla de otra forma.
- **En B, tocar la cabecera del Panel deja de abrir Estadísticas**; lo haría solo «Ver detalle».
- «Solo gastos» y las métricas Ingresos y Gastos de Tendencias siguen como hoy en las tres.

El código de la maqueta no está en el repo. Queda como parche en la Mini, con las capturas: `~/Claude/entregas/Yala--maquetas-hero-de-cada-vista/`.
