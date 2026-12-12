---
id: 2026-12-11-maquetas-fondo-campos-formularios
status: done
priority: low
area: "design-system"
created: 2026-12-11
updated: 2026-12-11
source: "encargo 2026-12-11-maquetas-fondo-campos-formularios · card YAL-398 (https://linear.app/yala-pe/issue/YAL-398/maquetas-el-fondo-de-los-campos-de-los-formularios)"
---
# Maquetas: el fondo de los campos de los formularios

Card: [YAL-398](https://linear.app/yala-pe/issue/YAL-398/maquetas-el-fondo-de-los-campos-de-los-formularios).

## Qué salió

- Maquetas con tres opciones, «hoy vs propuesta» en Claro, Oscuro y Liquid Glass, contraste WCAG y vista con letra
  grande: `docs/propuestas/2026-12-11-fondo-campos-formularios/index.html`, publicado en
  https://claude.ai/artifact/9yZbNtdRwfxvXC8peMnmdx.
- Ticket de implementación con la opción A por defecto: `tickets/backlog/2026-12-11-fondo-campos-formularios.md`.

## Lo que se encontró

El gris que vio Jürgen es el fondo de fila del `Form` de iOS (#2C2C2E en una hoja oscura). Lo usan ocho editores nuevos
de la 2.4 (cuotas, préstamo, metas, ventas en cuotas, préstamos a personas, conciliador). En Oscuro y Liquid Glass no
coincide con la tarjeta de Yala (#1C1C1F / #10101B). En Claro todo es blanco y coherente; lo gris ahí son los
controles propios de iOS (fecha, − +, selector), iguales en toda la app.

## Opciones

- **A (recomendada):** los formularios nuevos usan la tarjeta de Yala. Una superficie en toda la app; en Claro no cambia.
- **B:** el gris de iOS en todos los formularios. Más cambio y va contra la decisión del 5-dic («demasiado gris»).
- **C:** A más un contorno en cada campo de texto. Más claro dónde escribir, pero más cargado y distinto del resto.

## Decidido sin consultar

- La recomendación es A, por coherencia con la tarjeta de Yala y con la decisión de Jürgen del 5-dic. El diseño final es
  de Jürgen.
- Las hojas de configuración del Panel quedan fuera del alcance de A: no tienen campos de texto.
- Las maquetas son HTML con los colores medidos, no capturas modificadas.

## Evidencia

Capturas «antes» en `~/Claude/entregas/2026-12-11-maquetas-fondo-campos-formularios/evidencia/` (simulador aparte
«Fondo-campos 17 Pro», iOS 27.2).
