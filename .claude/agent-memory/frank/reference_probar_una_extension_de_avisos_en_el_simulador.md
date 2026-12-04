---
name: probar-una-extension-de-avisos-en-el-simulador
description: simctl push a Yala Dev falla con «Source is not authorized» sin permiso de avisos, y en modo -uitest la app nunca lo pide; planear el permiso antes de prometer la prueba
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Probar una extensión de avisos en el simulador"
---

`xcrun simctl push <udid> com.jurgenschmidt.yala.dev payload.apns` contesta «Repository could not save notification. Source is
not authorized» si Yala Dev no tiene permiso de avisos en ese simulador. `simctl privacy` no tiene servicio de notificaciones,
y con `-uitest` todos los caminos que piden el permiso lo saltan a propósito (Ajustes › Notificaciones, el editor de avisos,
el correo del banco con su gancho). Sin `-uitest` la app abre en la bienvenida, que pide iCloud.

Medido el 2026-11-29 (lote notificación sin duplicar, 03:50): además, tras la suite unitaria entera axe dejó de tocar
(«Timed out creating the simulator remote automation session») incluso tras reiniciar el simulador, así que tampoco se
pudo llegar al aviso de Presupuestos que sí pide el permiso real. Device MCP Free estaba espejando el iPhone 14.

**How to apply:** antes de prometer una prueba de una extensión de notificaciones en el simulador, conceder el permiso
ANTES de correr la suite unitaria (alerta de presupuesto → «Activar» → Permitir), o pedir a Jürgen el espejo del simulador.
Lo que sí se mide sin permiso: que la app escribe el App Group y que la extensión va embebida con sus textos. Ver también
[[simulador-con-borrado-armado-por-tests]].
