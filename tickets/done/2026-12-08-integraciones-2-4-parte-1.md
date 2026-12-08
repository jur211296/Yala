---
id: 2026-12-08-integraciones-2-4-parte-1
status: done
priority: high
area: settings
created: 2026-12-08
updated: 2026-12-08
source: Encargo «Integraciones 2.4 (parte 1 de 3)», ronda 2 aprobada por Jürgen el 8-dic (t2318u). Card tablero-integraciones-2-4-construir-la-pagina-y-m77n
---
# Integraciones 2.4, parte 1: la página, el detalle por integración, el «?» y los interruptores

## Qué cambia para la persona

- Ajustes › Preferencias termina en **Integraciones**. Las filas de Siri y Atajos, Avisos del banco, Correo del banco y
  Tu IA ya no están en Ajustes: se llega a sus pantallas desde el detalle de cada integración.
- Dos grupos: **Se anotan solos** (Avisos de apps, Apple Pay, Correos) y **Asistentes** (Siri, Claude, ChatGPT, Grok).
  Cada fila: ícono, nombre, chip de estado y flecha. Sin interruptores en la lista. Bajo el primer grupo, el candado.
- El **«?»** abre una hoja con una sección por integración (las tres IA juntas).
- La fila abre **siempre su detalle**. Sin conectar: qué hace falta y cuánto tarda, con «Empezar» (o «Seguir donde
  quedaste» si la guía guardó avance). Sin cuenta: «Necesita tu cuenta» y por qué. Conectada: el estado, el interruptor
  dentro, «Ver los pasos otra vez» y «¿Tienes problemas?».
- Interruptores: Avisos pausa **por app** (con la cuenta de cada app y «Añadir otra app»); Apple Pay pausa; en las IA,
  apagarlo **desconecta con confirmación**; Correos no lleva.
- «¿Tienes problemas?»: la guía de la web, su PDF y «Escribirle a Yala». Siri lleva al índice de guías.

## De dónde sale cada chip

| Chip | Dato |
|---|---|
| Avisos de apps | `BankNoticeActivityStore` + `BankNoticeStatus` por app: sin apps «Sin conectar»; todas en pausa «En pausa»; alguna callada «Revisar»; si no, «N apps» |
| Apple Pay | Borradores `applePay` o la última llegada que apunta ahora `ApplePayPendingStore.append` (App Group); la pausa, marca nueva del App Group |
| Correos | Cuenta (la regla de la fila vieja) · `BankEmailSetupStore` · `lastReceivedAtMs` (nunca → «Revisar») · borradores `emailAlert` de 30 días → «Leyendo N correos» |
| Claude, ChatGPT, Grok | `ConectaTuIAClient.connections()`; «Vuelve a conectar» = una IA vista conectada en esta cuenta que el conector dejó de listar sin que la persona la desconectara desde Yala |
| Siri | «Listo» |

**Aproximación del chip de Correos.** El servidor no guarda quién mandó cada correo: «Leyendo N correos» cuenta los
gastos que llegaron por correo a la Bandeja en los últimos 30 días (borradores `emailAlert`). Un correo que no era una
compra no cuenta.

## Lo que queda fuera (partes 2 y 3)

Las guías de pasos exactos y el cambio de «Banco» a «App» en Atajos (parte 2); la lectura de recibos de comercios en el
servidor (parte 3); la web (Jhon). Limitación conocida: con Apple Pay en pausa la acción de Atajos sigue avisando «por
revisar» (ticket `2026-12-08-apple-pay-en-pausa-el-aviso-dice-por-revisar`).

## Pruebas

- Unit: `YalaTests/Integraciones24/` (chips, pausa de Apple Pay en la cola, estado y pausa por app, IA vistas, guías de
  la web, plurales, los 16 idiomas, cableado de Ajustes).
- XCUITest: `YalaUITests/Integraciones24/Integraciones24UITests`; las pruebas viejas que llegaban a cada guía pasan por
  `XCUIApplication+Integraciones.swift`.
