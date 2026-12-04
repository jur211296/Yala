Yala
# Aviso del banco y Apple Pay: notificación push al llegar y la IA propone categoría y cuenta (Pro)
---
toca: gateway/src/mail/,gateway/src/push/,gateway/test/aviso-banco-push.test.ts,Yala/App/Services/BankEmailDraftService.swift,Yala/App/Services/ApplePayDraftService.swift,Yala/App/Logic/AvisoBancoIA/,YalaTests/AvisoBancoIA/,Yala/App/YalaAppDelegate.swift,Yala/Services/CloudSync/Groups/PushTokenRegistrar.swift,Yala/Services/CloudSync/Groups/PushTokenRegistrationClient.swift,Yala/App/Logic/PushBreadcrumb.swift,Yala/App/Logic/AvisoBancoPush/,YalaTests/AvisoBancoPush/,YalaUITests/AvisoBancoPush/,tickets/backlog/2026-11-27-aviso-banco-push.md,tickets/done/2026-11-27-aviso-banco-push.md
esfuerzo: high
cierre: cierra-sola
release: no
pruebas-ui: si
depende: Yala/ci-ui-rojo-y-testflight-2-3-build-12
---

Decisión de Jürgen (27-nov-2026 20:57 Lima; t2036u y t2037u): en **2.3** y con **prioridad alta** («me importa más que otras cosas»). Card del tablero: «Aviso del banco reenviado: notificación push apenas llega».

## Contexto
Hoy (verificado en `origin/2.3`): el banco manda el aviso a Gmail, el filtro lo reenvía a `auto+…@yalainbox.com`, el gateway lo lee (`gateway/src/mail/`) y lo deja en una cola de la cuenta. La app solo pregunta a esa cola al volver a primer plano (`BankEmailDraftService.syncIfNeeded`) y lo convierte en borrador de la Bandeja. Con la app cerrada, la persona no se entera de nada. Ya existe APNs en el gateway (`gateway/src/push/apns.ts`, usado por Grupos en `gateway/src/groups/routes.ts`) y el registro de tokens de la app (`PushTokenRegistrar`), hoy pensado para Grupos.

## Qué se pide
1. Cuando el gateway encola un movimiento leído de un aviso del banco, manda un push al iPhone de esa cuenta. Elige tú, con evidencia, entre un push visible con texto («Nuevo movimiento del banco: S/ 25.90 en Tambo, tócalo para revisarlo») o un push silencioso que despierte la app, cree el borrador y muestre una notificación local. Lo que el usuario debe ver: una notificación al poco de llegar el correo, que al tocarla abre la Bandeja en ese borrador. Privacidad: el monto y el comercio viajan solo en el payload de APNs y no se guardan ni se loguean (igual que `groups/notice.ts`).
2. El token de push queda registrado también para quien solo configuró el reenvío del banco (no solo para quien usa Grupos), con su baja al cerrar sesión o vaciar datos.
3. Sin duplicados: si el push llega y además la app abre, el borrador sale una sola vez (los ids apuntados de `BankEmailDraftService` ya lo evitan; compruébalo). Varios avisos seguidos se agrupan bien.
4. Respeta el permiso de notificaciones: si no está dado, pídelo en el momento adecuado del flujo de «Reenviar desde Gmail» (al terminar el paso 4), con texto claro.
5. Pruebas del gateway (`gateway/test/aviso-banco-push.test.ts`) y de la app (`YalaTests/AvisoBancoPush/`). Prueba real de punta a punta en el **iPhone 14** por DeviceMCP con un correo de prueba reenviado a la dirección de staging: llega la notificación con la app cerrada y al tocarla abre el borrador.
6. Ticket del lote en `tickets/backlog/2026-11-27-aviso-banco-push.md`, a `tickets/done/` al cerrar.

## Agregado por Jürgen (27-nov 21:32; t2038u y t2039u): capa de IA para Pro en correo y Apple Pay, en 2.3 con prioridad alta
Card: «Pro: la IA propone categoría y cuenta en lo que llega por correo del banco y Apple Pay». Hoy (verificado en `origin/2.3`): el correo ya pasa por IA en el gateway (`gateway/src/mail/read.ts`), pero solo extrae monto, comercio, fecha, banco y últimos 4 dígitos. La cuenta se elige por los 4 dígitos o por la moneda, y la subcategoría solo por `MerchantMemory`. Apple Pay (`ApplePayDraftService`) no usa IA: la cuenta sale de la tarjeta y la moneda, y la subcategoría de `MerchantMemory`. Imagen y voz sí le pasan a la IA las subcategorías y cuentas de la persona (ver `SiriIntentContextCache` y `DraftBuilder.fetchVisibleSubcategoryNames`).
1. **Solo para Pro** (y el cupo de prueba del correo): cuando `MerchantMemory` no da una subcategoría confiable o la cuenta no sale clara, la IA propone subcategoría y cuenta entre las de la persona, con la misma lógica y confianza que imagen y voz. El historial del comercio sigue mandando si existe.
2. **Correo:** dentro de la misma lectura del gateway, sin una segunda llamada si se puede (pasa la lista de subcategorías y cuentas sin datos sensibles, solo nombres). **Apple Pay:** una llamada a la IA por gasto, desde la app o por el proxy existente, solo si es Pro, con el registro de uso y coste de siempre (`ai/usage`).
3. El borrador sigue llegando a la Bandeja para aprobar; solo llega ya rellenado, con la marca de «sugerido» que usan imagen y voz.
4. Pruebas: unitarias de la decisión (historial gana, IA solo si falta, no-Pro sin IA) y prueba real con un correo de staging y un gasto de Apple Pay en el iPhone 14.
5. Sin datos nuevos en la política de privacidad: mismo proveedor que hoy. Si hiciera falta cambiar la política, es pregunta vital.
6. **Caso real de Jürgen (27-nov 21:33; t2040u):** aviso de BCP «Realizaste un consumo de S/ 69.00 con tu Tarjeta de Crédito BCP en MP*BENINO», tarjeta `************9523`, 27-nov 21:28. El borrador llegó con «Falta: Cuenta» y «Falta: Categoría». Lo de la categoría es esperable (el comercio no dice nada), pero **la cuenta debía salir**: el correo dice banco (BCP), tipo (tarjeta de crédito) y últimos 4 (9523). Hoy la IA del gateway solo extrae y la app elige con `CuentaSolaAlLeer` (los 4 dígitos solo casan si la cuenta tiene guardado `accountNumber`; nombre y tipo solo si hay una sola cuenta que encaje). Primero diagnostica con este caso exacto por qué no salió (qué devolvió la lectura y qué hizo la escalera). Después, haz que con banco + tipo + últimos 4 se elija la cuenta: la IA ve las cuentas de la persona (nombre, tipo, banco, moneda) y propone. Si la cuenta elegida no tenía los 4 dígitos guardados, ofrece guardarlos para la próxima. Fíjalo con una prueba que use este correo (sin datos personales: nombre del titular fuera).

## Despliegue
- Gateway primero a **staging**, prueba real en el iPhone 14 y, si todas las pruebas pasan, a **producción**, con el paso para volver a la versión anterior anotado en el cierre (decisión de Jürgen t2026u «Ya prod» para el gateway de este fin de semana). Si producción necesita un secreto de APNs que no está configurado, no lo inventes ni lo pidas por otro canal: es pregunta para Jürgen.
- Sin cambios de esquema de SwiftData, CloudKit ni Supabase; si crees que hace falta uno, es pregunta vital.

## Cómo trabajar
- Arranca sobre `origin/2.3` actualizado, en tu worktree. Justo antes del PR, `git fetch` y un solo rebase sobre `origin/2.3`.
- El lote «Cuenta y gateway 2.3» también toca `gateway/src/mail/` y espera a que este cierre: no toques lo que no está en `toca:`.
- Pipeline serial: limpiar, build `xcodebuild -jobs 2` sin simulador, encender un simulador, pruebas, apagarlo. Pruebas de interfaz: solo las que toca el cambio, la suite completa una vez al final, tope de 30 min, ninguna espera de más de 3 min sin avance.
- **Dispositivos:** en la Mini, un solo simulador. Tienes permiso explícito para usar un segundo simulador en la Max (tope 2) o el **iPhone 14** («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, con su candado de flota (`python3 ~/.claude/hooks/candado_dispositivo.py estado`); si está ocupado, sigue con simulador y no reintentes en bucle.
- Card: búscala con `tablero listar --proyecto yala --version 2.3 --buscar "notificación push"` y muévela a «in qa» con nota del PR.
- Da siempre una descripción corta, en español, a cada comando Bash. Modelo: Opus. Fable está prohibido.

## Cierre
- Entrega en un **artifact visual de Claude**: captura o video de la notificación en el iPhone, el borrador abierto y la prueba de staging y producción. Si hay video, también súbelo aparte para pasárselo a Jürgen al chat. No en Markdown, PDF ni documento de puro texto.
- Base 2.3, un solo PR, **sin firma de IA en commits ni PR**, con auto-merge activado.
- Lo vital, según el modo fijado al arrancar: en semiautónomo preguntas y esperas con la sesión viva; en nocturno dejas un checkpoint recuperable y una card «Espera decisión», sin mergear ni desplegar lo incompleto. Cierre autónomo con `/cerrar-total` cuando esté completo, con «Saltado o asumido sin preguntar» y «Decidido sin consultar» (motivo o «Nada»). Español neutro latinoamericano.

## Paso 0 — decisiones (resueltas en semiautónomo, 28-nov-2026)

1. **Push visible con texto + `content-available`**, no silencioso: Grupos ya midió que el silencioso no llega con la app cerrada a la fuerza ni con el presupuesto agotado. Texto por `loc-key` (idioma del teléfono), importe formateado por el gateway, `thread-id` `bank-mail` para agrupar. Monto y comercio solo en el payload.
2. **Token para el correo en el KV del gateway**: `/push/register` lo refleja (`pushtok:<usuario>:<token>`, 60 días), `/push/unregister`, el borrado de cuenta y un token muerto lo borran. Sin cambio de Supabase (g8_03 descartó a propósito una RPC «tokens de este usuario»).
3. **Registro también con el reenvío configurado** (`PushTokenRegistrar` y la baja del cierre de sesión miran Grupos **o** `BankEmailSetupStore`).
4. **Listas para la IA del correo en la misma lectura**: la app sube nombres de subcategorías y cuentas (clase y divisa) a `POST /mail/context` (KV, 90 días). Son personas en la nube (el reenvío exige la nube): esos nombres ya viven en sus datos de Yala. Mismo proveedor, sin cambio de política.
5. **La lectura extrae la clase de tarjeta o cuenta** (`account_kind`) y la app la usa para separar entre varias cuentas que casan (caso BCP Crédito / BCP Débito). Determinista, también sin Pro.
6. **Orden**: regla › 4 dígitos › nombre › palabras (+clase) › IA › única en la divisa. Subcategoría: historial › IA.
7. **Apple Pay**: `text.parse` desde la app, solo Pro y solo si falta algo, rellenando después de guardar si la persona no lo cambió.
8. **Marca «Sugerido por Yala IA»** en la fila de la Bandeja, apuntada en el teléfono (sin cambio de modelo); otro aparato no la ve (residual).
9. **Guardar los 4 dígitos**: oferta en la hoja del borrador cuando la cuenta puesta no los tiene.
10. **Tocar la notificación**: deep link `inbox/mail/<id>`; si el borrador no existe aún, se trae y se abre su hoja.
11. **Permiso**: aviso propio al terminar el último paso de configuración de la guía (paso 4 en Gmail), luego el del sistema.
12. **Despliegue**: staging, prueba en el iPhone 14, producción; APNs ya está como secreto en los dos entornos (wrangler.toml).
