---
id: maquetas-ciclo-dia-de-pago
status: done
priority: medium
area: "design, periods"
created: 2026-12-25
updated: 2026-12-25
card: YAL-27
source: "encargo 2026-12-25-maquetas-ciclo-dia-de-pago"
---

# Tres propuestas para un mes que va de día de pago a día de pago

Propuesta visual, sin cambios en la app. Jürgen elige propuesta y nombre en el artifact, y con eso se escribe el encargo de implementación.

Artifact: https://claude.ai/artifact/MmZa3NG5kUPYsN5btE22CW (privado: la organización no permite compartirlo con enlace)

## Qué se propone

Es una opción más del selector: «Este mes» no cambia.

| | A · En el menú (recomendada) | B · Un ajuste | C · Una hoja de período |
|---|---|---|---|
| Dónde se elige el día | La primera vez que tocas la opción; luego, en el mismo menú | Ajustes › Personalización › Calendario | Al pie de la hoja |
| Cómo se lee en el Panel | Nombre y, debajo, las fechas | Solo las fechas | Nombre y, debajo, las fechas |
| Lo que pierde | El menú crece dos filas | Se descubre poco y el menú ya no cabe entero | Cambia el menú para todos y añade peso |

Nombre recomendado: **«Mi mes»**. «De pago a pago» se confunde con los pagos planificados; «Mes financiero» suena a contabilidad.

Referencias de Mobbin: Ubank, Buddy, stoic. y Monzo.

## Lo que hay que resolver al implementar

- **Avisos de Estadísticas:** la maqueta no los cambia y siguen diciendo «cierra el 31 dic» con el ciclo elegido.
- **«Período predeterminado» de Ajustes:** debería admitir el ciclo. Informes y widgets no están dibujados.
- **Alto del menú:** en A cabe entero hasta en el iPhone SE solo si «Día de pago: 28» va en una línea y en la sección de «Personalizado». Con dos líneas y separador propio, «Personalizado» quedaba fuera también en el Pro Max.
- **Letra grande:** en Presupuestos las fechas del título se parten en dos líneas, y la píldora del Panel queda desalineada en A y C.
- **Días 29 a 31:** en los meses cortos empieza el último día.
- **Pago quincenal:** fuera de este alcance.

## Cómo se montó

La maqueta reutiliza el período personalizado con el rango del ciclo; las cifras las calcula la app. Datos de ejemplo, con el sueldo movido al día 28. El código no está en el repo: queda como parche, con las capturas, en la Mini: `~/Claude/entregas/Yala--maquetas-ciclo-dia-de-pago/`.
