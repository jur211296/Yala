Yala
# Dividir una boleta y Compartido: «Entre los que participan», redondeo, empates y marca «(tú)»
---
toca: Yala/App/Views/DividirBoleta/, Yala/Services/Groups/DebtSimplificationService.swift, Yala/App/Views/Groups/GroupMemberRow.swift
esfuerzo: medium
cierre: cierra-sola
---

## Contexto
Lote L08 del roadmap de Jürgen (2-dic), puesto 10 de 2.3.1. Está decidido el rótulo neutro «Entre los que participan» en lugar de «Entre todos» donde la línea va solo a quienes participan. Todo Compartido es gratis; nada de esto va detrás de Pro.
Versión de trabajo: **2.3.1** (decisión de Jürgen, 2-dic: 2.3.1 sale primero y se integra en la rama `2.3.1`, creada desde el tag `v2.3`; al publicar se mergea a `2.4`). Parte de `origin/2.3.1` y abre el PR con destino `2.3.1`. NADA entra en `2.3` ni en `1.0` (Apple aún revisa 2.3). Antes de mergear, el PR debe pasar tests y coverage-index; si el ruleset de `2.3.1` todavía no existe (lo prepara el lote de ramas y CI), verifica tú esos dos checks a mano antes de mergear y no actives auto-merge sin ellos. Orden y criterio: `docs/roadmap/2.4/README.md` en `origin/2.4`.
Cards del lote: «Grupos «Desde un recibo»: el chip dice «Entre todos» también en una línea que va solo a los que comen»; «Dividir una boleta: con «Nero pagó el ceviche y la chicha entre todos», sin coma, el ceviche queda «Entre todos»»; «Dividir una boleta: el redondeo por línea deja siempre el céntimo de menos a la última persona»; «Ante un empate, «quién paga a quién» en un grupo puede salir distinto en cada apertura y en cada resumen compartido»; «Al unirte a un grupo por enlace, tu nombre no lleva la marca «(tú)» hasta que reabres la app».

## Qué se pide
Resuelve las cinco cards con test cada una. En el redondeo reparte el céntimo sobrante de forma justa y estable; en los empates, desempata de forma determinista (mismo resultado en cada apertura y en el resumen compartido, y en todos los dispositivos). Mantén la regla: «Entre los que participan» (rótulo decidido) en todas las localizaciones existentes.

## Cómo trabajar
- Primero lee las cards del lote en el tablero (`tablero.py ver`), con su contexto, y el roadmap en `docs/roadmap/2.4/README.md` (rama `origin/2.4`). Lo que ya esté resuelto en el código, ciérralo con evidencia sin reescribirlo.
- Pruébate sola al máximo, como en /barrido-qa: simulador, tests y capturas antes y después (`capturas/antes.png` y `capturas/despues.png` en el worktree; lista esas rutas en el cierre). Puedes usar un segundo simulador si hace falta (en la Max el tope es 2; en la Mini 1) o el iPhone 14 por Device MCP con su candado. Solo pasa a «in qa» a nombre de Jürgen lo que sí o sí necesita un iPhone real, con un guion corto; lo demás va a done con evidencia. La accesibilidad y los casos límite muy improbables que no pierdan datos pasan a done dando el código por bueno.
- Presupuesto de pruebas de interfaz: solo las que toca el cambio y la suite completa una vez al final; si una falla 2 veces por timeout, anótala como inestable y sigue; tope de 30 min en pruebas de interfaz; ninguna espera de más de 3 min sin escribir avance; antes de compilar mira la carga de la máquina.
- Textos nuevos en español neutro latinoamericano, con todas las localizaciones que ya tenga la app.
- Cada cambio con su test que fije el comportamiento. Las cards del lote ya existen: enlázalas y muévelas con `tablero`; cualquier ticket nuevo lleva su card. Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala.
- Si aparece una decisión vital, déjala como card «Espera decisión» a nombre de Jürgen según el modo de la sesión.

## Cierre
Cierra sola con /cerrar-total cuando el trabajo esté completo. Incluye en el cierre las secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar».

## Paso 0 — decisiones (resueltas por la sesión, modo semi; se discuten en el PR)

1. **Rótulo neutro solo en Grupos «Desde un recibo».** Dividir una boleta sigue con «Entre todos»: allí son todas las personas de «¿Entre quiénes?», así que es verdad. El chip dice «Entre todos» cuando la frase o la revisión lo dijeron (`saysEveryone`, opción C del 1-dic) y «Entre los que participan» en el resto. Texto en los 16 locales.
2. **«Todos» y un nombre en la misma línea: gana el nombre.** Antes ganaba «todos». Se arregla en dos capas: el prompt enseña la frase sin coma (`"Nero pagó el ceviche y la chicha entre todos"` → ceviche `["Nero"]`, chicha `["@all"]`) y el resolvedor da el nombre si la IA los junta. Los extras (`saidExtra`) no cambian. Tres tests viejos que fijaban «todos gana» se actualizan.
3. **Redondeo: el céntimo que sobra va a quien menos céntimos de más lleva; empatados, al primero.** Es estable (mismo orden de líneas = mismo resultado) y vale para Grupos y Dividir una boleta (`evenSplit(_:among:leftovers:)`). El proporcional sigue por mayor resto. Con la boleta del barrido: Yo 38.67, Ana 38.66, Nero 97.67.
4. **Empates en «quién paga a quién»: por céntimos y luego por id de miembro.** Es determinista en cada apertura y en todos los dispositivos. Las divisas, en orden de código. Sin cambio de servidor: el resumen compartido sale del mismo cálculo.
5. **«(tú)»: unión del flag y la identidad resuelta**, el molde de `GroupMembersView`. Va en GroupMemberRow, GroupSplitEditorCard, MemberPickerView, InviteLinkService (×2) y la red `cannotRemoveSelf` de `GroupService.removeMember`. Fuera de este lote: el guard de «me expulsaron» de AppBootstrapper (borrado destructivo, fuera del `toca`). Va a un ticket aparte con card.
6. **Device-QA:** ninguna card pide iPhone real. El prompt contra la IA real se anota en el PR como comprobación de staging opcional. Las cinco cards pasan a done con tests y capturas.
