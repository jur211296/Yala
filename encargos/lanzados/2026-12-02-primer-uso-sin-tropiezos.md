Yala
# Primer uso sin tropiezos: nuevo registro sin cuentas, instalación por grupo, idioma y bienvenida
---
toca: Yala/App/Views/Transactions/AccountSelectorSheet.swift, Yala/App/Views/Transactions/NewTransactionView.swift, Yala/App/Views/Groups/GroupExpenseFormView.swift, Yala/App/Views/Onboarding/, Yala/Services/Groups/GroupsOnlySignUpPreferenceReset.swift, Yala/App/ContentView.swift
esfuerzo: high
cierre: cierra-sola
---

## Contexto
Lote L07 del roadmap de Jürgen (2-dic), puesto 2 de 2.3.1. Son los bugs que ve todo usuario nuevo; Jürgen los priorizó antes que el resto de producto.
Versión de trabajo: **2.3.1** (decisión de Jürgen, 2-dic: 2.3.1 sale primero y se integra en la rama `2.3.1`, creada desde el tag `v2.3`; al publicar se mergea a `2.4`). Parte de `origin/2.3.1` y abre el PR con destino `2.3.1`. NADA entra en `2.3` ni en `1.0` (Apple aún revisa 2.3). Antes de mergear, el PR debe pasar tests y coverage-index; si el ruleset de `2.3.1` todavía no existe (lo prepara el lote de ramas y CI), verifica tú esos dos checks a mano antes de mergear y no actives auto-merge sin ellos. Orden y criterio: `docs/roadmap/2.4/README.md` en `origin/2.4`.
Cards del lote: «Nuevo registro sin cuentas: la hoja «Cuenta» dice «Aún no tienes cuentas» y no deja crear una»; «Instalación nueva por «Dividir gastos con amigos»: un minuto de espera y el aviso de que se perderán 82 cambios que la persona no hizo»; «Al entrar en Yala por un grupo, la app olvida el idioma que acabas de elegir y vuelve a preguntarlo»; «Quien venía a crear su primer grupo lo pierde si la app tiene que relanzarse al entrar con su cuenta»; «Al abrir una invitación con la bienvenida en pantalla, otra hoja en cola puede abrirse encima de la bienvenida».

## Qué se pide
Resuelve las cinco cards, en ese orden, midiendo antes en el simulador con una instalación limpia (usuario sin cuentas, entrada por «Dividir gastos con amigos», entrada por invitación). Para la hoja «Cuenta» sin cuentas, que el usuario pueda crear una desde ahí sin salir del registro. Para el aviso de «se perderán 82 cambios» y el minuto de espera, encuentra la causa (mídela) y evita tanto la espera como el aviso falso. Un solo PR y un solo cierre para las cinco.

## Cómo trabajar
- Primero lee las cards del lote en el tablero (`tablero.py ver`), con su contexto, y el roadmap en `docs/roadmap/2.4/README.md` (rama `origin/2.4`). Lo que ya esté resuelto en el código, ciérralo con evidencia sin reescribirlo.
- Pruébate sola al máximo, como en /barrido-qa: simulador, tests y capturas antes y después (`capturas/antes.png` y `capturas/despues.png` en el worktree; lista esas rutas en el cierre). Puedes usar un segundo simulador si hace falta (en la Max el tope es 2; en la Mini 1) o el iPhone 14 por Device MCP con su candado. Solo pasa a «in qa» a nombre de Jürgen lo que sí o sí necesita un iPhone real, con un guion corto; lo demás va a done con evidencia. La accesibilidad y los casos límite muy improbables que no pierdan datos pasan a done dando el código por bueno.
- Presupuesto de pruebas de interfaz: solo las que toca el cambio y la suite completa una vez al final; si una falla 2 veces por timeout, anótala como inestable y sigue; tope de 30 min en pruebas de interfaz; ninguna espera de más de 3 min sin escribir avance; antes de compilar mira la carga de la máquina.
- Textos nuevos en español neutro latinoamericano, con todas las localizaciones que ya tenga la app.
- Cada cambio con su test que fije el comportamiento. Las cards del lote ya existen: enlázalas y muévelas con `tablero`; cualquier ticket nuevo lleva su card. Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala.
- Si aparece una decisión vital, déjala como card «Espera decisión» a nombre de Jürgen según el modo de la sesión.

## Cierre
Cierra sola con /cerrar-total cuando el trabajo esté completo. Incluye en el cierre las secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar».

## Paso 0 — decisiones (resueltas por la sesión, modo semi; discutibles en el PR)

1. **Hoja «Cuenta» sin cuentas.** Cuando la persona no tiene NINGUNA cuenta activa, toda hoja de selección de cuenta
   ofrece «Crea tu primera cuenta» (texto ya traducido del Panel), abre el formulario de cuenta encima y vuelve con la
   cuenta puesta, sin cerrar el registro ni el gasto de grupo. Se hace en `AccountSelectorSheet` (una pieza común), así
   que cubre Nuevo registro, Nuevo gasto de Grupos y el resto de selectores con el mismo callejón. Con divisa fija (gasto
   de grupo, liquidación) solo se pone la cuenta nueva si está en esa divisa. Sin texto nuevo. Con cuentas que no casan
   con un filtro, sin cambio (fuera de alcance; va a «Encontrado» si aplica).
2. **«82 cambios» y el minuto de espera.** Primero se mide qué cuenta el contador en una instalación nueva; el arreglo va
   en el contador (`PersonalExportPendingCounter`): lo que la app escribe sola no es un cambio de la persona. Si el
   contador da 0, la espera termina en el acto y el aviso no sale. El texto «Sesión cerrada» de «Ya casi está» en una
   instalación nueva por la puerta de Grupos se cambia si se encuentra el punto donde se elige, sin texto nuevo si ya
   existe uno neutro.
3. **Idioma recién elegido.** Opción 1 del ticket: el selector de idioma deja una marca local con el idioma elegido y la
   fecha (no viaja al iCloud-KV); el reinicio de preferencias del alta solo-grupos conserva el idioma si coincide con esa
   marca y es de las últimas 24 h. Así no vuelve el idioma de un dueño anterior.
4. **Intención de crear el primer grupo tras relanzar.** Testigo durable propio (no `WelcomePendingDestinationStore`,
   que decide el montaje del almacén): se escribe en `adoptCompleteAccountFromGroups`, caduca a las 24 h, y al entrar a la
   app tras el relanzamiento deja la pestaña Grupos con el formulario de crear grupo. Se borra al consumirse.
5. **Hoja encima de la bienvenida.** Ya resuelto en el código desde el 13-oct (el drenaje termina con
   `defer { updateContentViewReadiness() }`, que bloquea la matriz en el acto tras reabrir el Welcome). Se cierra con
   evidencia y un test que fija el cableado, sin reescribirlo.
6. **Proceso.** Un PR a `2.3.1` (no a `2.3`). Si el ruleset de `2.3.1` no exige checks, se verifican `tests` y
   `coverage-index` a mano antes de mergear y no se activa auto-merge sin ellos.
