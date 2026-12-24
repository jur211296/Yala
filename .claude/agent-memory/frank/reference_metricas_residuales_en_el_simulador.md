---
name: reference-metricas-residuales-en-el-simulador
description: Si solo cae `sinStart_todoEsNoOp` (MetricsServiceTests), el simulador guarda eventos de una apertura normal de Yala Dev; se quita esa clave, no es tu cambio
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Rojo de métricas por restos del simulador"
---

`MetricsServiceTests/sinStart_todoEsNoOp` exige vacía la cola `metrics.pendingEvents` de `.standard`, que es la del contenedor real de Yala Dev en el simulador. Si alguien abrió la app sin `-uitest`, la cola sobrevive a las reinstalaciones y el rojo sale siempre. Medido el 2026-12-22 en la Mini: 3 eventos con el mismo UUID en tres contenedores seguidos.

**Cómo se confirma:** el plist (`simctl get_app_container <udid> com.jurgenschmidt.yala.dev data`, `Library/Preferences/`) trae `metrics.pendingEvents`.

**Cómo se quita:** con `sim-lock.sh`, simulador apagado y copia del plist: `plutil -remove 'metrics\.pendingEvents' <plist>`. `simctl spawn … defaults delete` no sirve: no encuentra el dominio. La ruta del contenedor cambia en cada instalación: pídela justo antes.
