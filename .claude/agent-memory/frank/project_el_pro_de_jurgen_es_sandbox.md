---
name: el-pro-de-jurgen-es-sandbox
description: El Yala Pro de Jürgen viene de TestFlight (Sandbox): en producción nunca llega al derecho por cuenta; cualquier función que mire Pro solo por cuenta le dirá Free.
metadata:
  type: project
  indice: estado-del-trabajo
  titulo: "El Pro de Jürgen es Sandbox"
---

Medido el 2026-11-29 (solo lectura en D1 de producción): la cuenta de Jürgen no tiene fila en `account_entitlements`; su
suscripción está en `attest_keys` (por dispositivo) y se renueva cada 24 h, la cadencia de TestFlight. El bind por cuenta
rechaza a propósito el Sandbox en producción. Por eso «Correo del banco» le decía «Ya usaste tus correos de prueba» siendo
Pro (se arregló quitando el cupo, no tocando el bind).

**Why:** Jürgen prueba 2.3 por TestFlight, así que casi siempre es el primer «Pro que no se reconoce» que llega como bug.

**How to apply:** ante un «soy Pro y X me trata como Free», mira primero si X lee Pro solo por cuenta (`account_entitlements`)
y si quien lo reporta está en TestFlight; no es un fallo del enlace de la app. Las funciones con fallback por dispositivo
(IA, App Attest) no lo sufren. Relacionado: [[el-gateway-desplegado-no-es-2-3]].
