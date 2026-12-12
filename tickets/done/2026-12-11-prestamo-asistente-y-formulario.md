---
id: 2026-12-11-prestamo-asistente-y-formulario
status: done
priority: medium
area: planning
created: 2026-12-11
updated: 2026-12-12
source: Encargo «Préstamo: asistente y formulario que cambian cuando es préstamo» (card YAL-393, https://linear.app/yala-pe/issue/YAL-393/prestamo-asistente-y-formulario-que-cambian-cuando-es-prestamo). Punto 2 (opción A) de tickets/backlog/2026-12-11-prestamo-como-recurrente.md, más «más cariño de UI al formulario» y «que el asistente se adapte según si es préstamo».
---
# Préstamo: el asistente y el formulario cambian cuando es un préstamo

Card: [YAL-393](https://linear.app/yala-pe/issue/YAL-393/prestamo-asistente-y-formulario-que-cambian-cuando-es-prestamo).
Pieza 2 de 4 del ticket `tickets/backlog/2026-12-11-prestamo-como-recurrente.md` (las otras: la fila en la lista, la
pantalla propia y el logo del banco). El backlog lo cierra la pieza del logo.

## Qué cambia para quien usa Yala

- **«Nuevo pago planificado» tiene la tarjeta «Préstamo del banco»** en el primer paso. Elegirla cambia las preguntas:
  nombre (con «Préstamo personal» propuesto), cuenta, «¿Cuánto te prestaron?», «¿Qué tasa te cobran?» (TEA o «Sin
  intereses», con la cuota calculada debajo mientras se escribe), número de cuotas, día de pago, primera cuota,
  «¿Cuántas cuotas llevas pagadas?» (solo si la primera ya pasó; se proponen las vencidas), cuota del banco (opcional),
  desembolso (por defecto no se registra; «Sí, como ingreso» lo registra en la cuenta con su fecha) y el resumen con la
  cuota, el interés total y cuándo terminas.
- **El formulario tiene la fila «Es un préstamo» arriba.** Encendida esconde el tipo, el monto, la frecuencia, «Cambia
  cada vez», suscripción, fecha de fin y «Activo», y enseña el préstamo agrupado en tarjetas: «Préstamo» (monto, TEA,
  cuotas), el resumen vivo «Tu cuota cada mes», «Cuándo» (día de pago, primera cuota, ya llevo pagadas), «Lo que cobra
  el banco» y, al crear, el desembolso.
- **Editar un préstamo abre ese formulario con la fila encendida** (antes abría un formulario propio). Apagarla pregunta
  «¿Dejarlo como pago recurrente?» y lo deja mensual, con su cuota, su historial y su fecha de fin.
- La cuota sigue el método francés (S/ 10,000 al 18.5 % en 24 cuotas = S/ 494.88) y editar sin tocar el calendario no
  reactiva un préstamo terminado (`PrestamoBancoLogic.alGuardar`).

## Cómo quedó por dentro

- `PrestamoBancoEditorView` es ahora la puerta al formulario con `startsAsLoan: true`; ahí viven `PrestamoBorrador` (lo
  que se escribe, el mismo en asistente y formulario), las secciones del formulario y `PrestamoResumenVivo`.
- `AsistentePagoPlanificadoLogica.Paso` suma siete pasos `prestamo*`; `pasos(esPrestamo:primeraPasada:)` los ordena.
  El tipo vive en el asistente (`estado.esPrestamo`), no en `FirstScheduledPaymentFlowLogic.Kind`: Primeros pasos no
  cambia.
- `AsistentePrestamoCreador` guarda el préstamo y el desembolso (molde `MetasServicio.registro`).
- `PrestamoBancoLogic` suma lo puro: TEA válida, día de pago en el mes, primera cuota propuesta, pagadas por fecha.
- Textos en `Yala/Utils/L10n+PrestamoAsistente.swift`, 40 claves en los 16 idiomas.

## Pruebas

- `YalaTests/PrestamoAsistente/PrestamoAsistenteLogicaTests` y `PrestamoAsistenteGuardadoTests`.
- `YalaUITests/PrestamoAsistente/PrestamoAsistenteUITests` (asistente completo y la fila del formulario).
