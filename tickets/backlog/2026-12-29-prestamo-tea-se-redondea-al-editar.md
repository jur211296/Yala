---
id: 2026-12-29-prestamo-tea-se-redondea-al-editar
status: backlog
priority: low
area: "app, scheduled-payments"
created: 2026-12-29
updated: 2026-12-29
source: Encontrado en YAL-830 (PAGO-64), leyendo el código.
toca:
  - Yala/App/Views/Planning/Cuotas24/PrestamoBancoEditorView.swift
---
# Editar un préstamo del banco puede mover un poco su cuota

Es el mismo fallo que PAGO-64 en las compras en cuotas: `PrestamoBorrador.cargado` escribe la TEA con dos decimales y `datos` la
lee de vuelta. Un préstamo con más de dos decimales de TEA, sin cuota del banco escrita, cambia de cuota al editar cualquier otra
cosa. Leído en el código, sin medir en pantalla.

**Arreglo:** usar `TeaEditable`, que guarda la tasa exacta mientras la persona no toque el campo.
