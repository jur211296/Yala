Yala
# Bandeja: la capa de IA liviana limpia el nombre, propone con qué se junta cada cobro y mejora categoría y cuenta
---
toca: Yala/App/Logic/BandejaPlanificadoMatchLogic.swift, Yala/App/Logic/InboxMatchLogic.swift, Yala/Services/BankEmail/, Yala/App/Intents/ApplePayPendingStore.swift, gateway/src/
esfuerzo: high
cierre: cierra-sola
---

## Contexto
Lote L10 del roadmap de Jürgen (2-dic), puesto 4 de 2.3.1. Decisión de la ronda 2: la Bandeja con IA usa un histórico de comercios compartido y anónimo (solo comercio y categoría, nada de montos, cuentas ni personas). El texto de la política de privacidad de ese histórico NO va en este lote: sale con el lote Legal, después de que 2.3 pase a `1.0`. Este lote deja el código listo y, mientras la política no esté publicada, el uso del histórico compartido queda detrás de un interruptor apagado por defecto que enciende ese lote.
Versión de trabajo: **2.3.1** (decisión de Jürgen, 2-dic: 2.3.1 sale primero y se integra en la rama `2.3.1`, creada desde el tag `v2.3`; al publicar se mergea a `2.4`). Parte de `origin/2.3.1` y abre el PR con destino `2.3.1`. NADA entra en `2.3` ni en `1.0` (Apple aún revisa 2.3). Antes de mergear, el PR debe pasar tests y coverage-index; si el ruleset de `2.3.1` todavía no existe (lo prepara el lote de ramas y CI), verifica tú esos dos checks a mano antes de mergear y no actives auto-merge sin ellos. Orden y criterio: `docs/roadmap/2.4/README.md` en `origin/2.4`.
Cards del lote: «Bandeja: la capa de IA liviana también limpia el nombre y propone con qué planificado o pendiente se junta cada cobro»; «IA: predecir mejor categoría y cuenta en voz e imagen (comercios conocidos y nombres de cuentas)»; «Reenvío desde Gmail: avisar de que Gmail reenvía todo el correo, no solo el del banco».

## Qué se pide
Resuelve las tres cards. La capa de IA liviana corre en correo, Apple Pay y aviso del banco: limpia el nombre del comercio y propone con qué planificado o pendiente se junta cada cobro (reusa lo que deje el lote de emparejar de la Bandeja si ya está en `2.3.1`; si todavía no, no lo dupliques: deja el punto de enganche). Mide con datos de ejemplo la tasa de acierto antes y después. En «Reenvío desde Gmail», el aviso debe decir claro que Gmail reenvía todo el correo, no solo el del banco. La card «Política de privacidad: histórico de comercios anónimo…» NO la cierres: déjala enlazada al lote Legal con una nota de qué texto hace falta.

## Cómo trabajar
- Primero lee las cards del lote en el tablero (`tablero.py ver`), con su contexto, y el roadmap en `docs/roadmap/2.4/README.md` (rama `origin/2.4`). Lo que ya esté resuelto en el código, ciérralo con evidencia sin reescribirlo.
- Pruébate sola al máximo, como en /barrido-qa: simulador, tests y capturas antes y después (`capturas/antes.png` y `capturas/despues.png` en el worktree; lista esas rutas en el cierre). Puedes usar un segundo simulador si hace falta (en la Max el tope es 2; en la Mini 1) o el iPhone 14 por Device MCP con su candado. Solo pasa a «in qa» a nombre de Jürgen lo que sí o sí necesita un iPhone real, con un guion corto; lo demás va a done con evidencia. La accesibilidad y los casos límite muy improbables que no pierdan datos pasan a done dando el código por bueno.
- Presupuesto de pruebas de interfaz: solo las que toca el cambio y la suite completa una vez al final; si una falla 2 veces por timeout, anótala como inestable y sigue; tope de 30 min en pruebas de interfaz; ninguna espera de más de 3 min sin escribir avance; antes de compilar mira la carga de la máquina.
- Textos nuevos en español neutro latinoamericano, con todas las localizaciones que ya tenga la app.
- Cada cambio con su test que fije el comportamiento. Las cards del lote ya existen: enlázalas y muévelas con `tablero`; cualquier ticket nuevo lleva su card. Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala.
- Si aparece una decisión vital, déjala como card «Espera decisión» a nombre de Jürgen según el modo de la sesión.

## Cierre
Cierra sola con /cerrar-total cuando el trabajo esté completo. Incluye en el cierre las secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar».

## Paso 0

Medido antes de decidir (2-dic, sobre `origin/2.3.1`):

- **El histórico de comercios anónimo ya existe y salió en `v2.3`**: «Comercios en común» (`gateway/src/comercios-comun/`,
  `Yala/Services/ComerciosEnComun/`), solo comercio y tipo, con «No aportar» en Perfil. La política web ya lo describe
  en es, en, de, fr, it y pt (`privacyCommonMerchantsText`). No se construye otro ni se apaga lo publicado.
- Lo que este lote añade y SÍ manda datos nuevos a la IA (OpenAI): el aviso del banco (hoy no pasa por IA), Apple Pay
  para todos (hoy solo Pro) y los planificados y pendientes cercanos (nombre, importe, fecha, cuenta) para proponer la
  pareja. La política de hoy no lo dice ⇒ eso es lo que va detrás del interruptor.

Decisiones:

1. **Interruptor `BANDEJA_IA`** en el gateway: `on` en staging, `off` en producción. Lo publica `/config`
   (`ai.bandejaIA`) y la tarea lo comprueba también en el servidor; apagado, la app no manda nada y siguen las reglas.
   Lo enciende el lote Legal al publicar la política.
2. **Tarea nueva `inbox.enrich`** (cubo `inbox`, gratis para todos con cupo diario: Free 40, Pro 200). Misma fila que la
   lectura del correo (OpenAI `gpt-6-luna`, esfuerzo bajo, JSON estricto): sin proveedor nuevo.
3. **La IA nunca une sola**: su pareja solo sube un planificado de «no casa» a «se pregunta», y descarta para ese cargo
   las parejas que solo casaban por nombre. Las reglas fuertes (alias aprendido, importe) mandan siempre.
4. **Limpiar el nombre**: el correo lo hace en su lectura de siempre (`merchant_name`, sin coste nuevo, sin
   interruptor); Apple Pay y el aviso, en la tarea nueva. La memoria de comercios se busca con el limpio y, si no da
   nada, con el original (lo aprendido antes no se pierde).
5. **Categoría y cuenta**: las mismas reglas de mando de `AvisoBancoIALogica` (solo rellena lo vacío, confianza ≥ 0,5,
   marca «Sugerido»). Con el interruptor apagado Apple Pay sigue como en 2.3 (Pro, `text.parse`).
6. **L09 no está en `2.3.1`**: no se toca el orden por importe del emparejador; el enganche es el parámetro de parejas
   de la IA en `BandejaPlanificadoMatchLogic.questions`.
7. **Gmail**: aviso propio y visible en el paso de agregar la dirección, en los 16 idiomas. El aviso «con datos» (contar
   correos que no son del banco) queda fuera: va en «Encontrado».
8. **Medición**: banco del gateway con casos de ejemplo (Apple One/iCloud y otros), antes (reglas) y después (reglas +
   IA), con la clave de OpenAI del banco en la Mini.
