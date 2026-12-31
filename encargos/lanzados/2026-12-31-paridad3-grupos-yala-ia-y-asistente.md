---
card: YAL-936
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
toca: webapp/src/client/app/DividirBoleta.tsx, webapp/src/client/app/Grupos.tsx, webapp/src/client/app/GrupoGestion.tsx, webapp/src/client/app/api.ts, webapp/src/client/app/grupos/AsistenteGrupo.tsx, webapp/src/client/app/yala-ia/Formulario.tsx, webapp/src/client/app/yala-ia/intencion.ts, webapp/src/client/i18n/areas/grupos-ayuda.ts, webapp/src/worker/ia.ts, webapp/test/paridad3-grupos-ayuda/, webapp/test/ia/puerta.test.ts, tickets/backlog/2026-12-29-paridad-grupos-apuntar-con-ayuda.md, tickets/in-progress/2026-12-29-paridad-grupos-apuntar-con-ayuda.md, tickets/done/2026-12-29-paridad-grupos-apuntar-con-ayuda.md
---

# Grupos en la web: apuntar con Yala IA y crear el grupo con el asistente

## Contexto

Es la continuación de YAL-880. Aquella sesión cerró siete de sus ocho arreglos y paró por el tope de compactaciones (ADR-152 de casa). Queda GRU-52, del ticket `tickets/in-progress/2026-12-29-paridad-grupos-apuntar-con-ayuda.md`: apuntar gastos de grupo por voz, foto o chat, y crear el grupo con ayuda de Yala. Es para la 2.4 y su PR va a `2.4`.

**Rama de trabajo.** Arranca sobre la rama base `origin/2.4`, sin esperar el CI ni el merge del PR anterior de Personas y grupos (https://github.com/jur211296/Yala/pull/1819). Justo antes de abrir el PR, haz `git fetch` y un solo rebase sobre `origin/2.4`, conservando los cambios de otras sesiones, y después corre las pruebas una vez. Si aún no existe `tickets/in-progress/2026-12-29-paridad-grupos-apuntar-con-ayuda.md`, usa el mismo ticket en `tickets/backlog/`.

Hay encargos anteriores en la cola que tocan algunos de estos archivos (`Grupos.tsx`, `GrupoGestion.tsx`, `api.ts` y `worker/ia.ts`): conserva lo que ya hayan cambiado.

**Ya hecho en YAL-880, no lo repitas:** GRU-54 (pendiente de grupo desde la Bandeja), GRU-29 (archivados) y GRU-44 (descarga), además de todo el ticket de personas.

**Ejemplo y prueba de cierre:** «Pagué 60 del taxi con Ana y Bruno»: en la app queda listo; en la web hay que escribirlo a mano.

## Qué se pide

1. **Apuntar con ayuda, desde el grupo.** Un botón «Apuntar con Yala IA» en las acciones del grupo (`.gru-acc`, `Grupos.tsx`) abre «Dividir una boleta» (`DividirBoleta.tsx`) con una entrada más: escribirlo. El iPhone usa el mismo lector para voz, foto y texto.
   - Hoy `Fuente` es `"foto" | "voz" | "mano"` y `Paso` es `"origen" | "revisar" | "resultado"`. Añade `"texto"`. Si todo queda claro y no hay nombres sin casar (`sinCasar`), salta directo a `resultado`; la descripción es la de la línea única.
   - Quién pagó: tú por defecto, y se puede cambiar antes de guardar. El lector no devuelve quién pagó.
   - Guarda con lo que ya existe: `guardarEnGrupo`, `POST /api/grupos/gasto-exacto`.
2. **La ruta nueva, `POST /api/ia/boleta/texto`** (`webapp/src/worker/ia.ts`). Igual que la de voz (`manejarBoletaDeVoz`), sin transcribir: el mismo `promptDeBoleta` y el mensaje `Dictated note:\n<texto>`, con la tarea `receipt.voice`. Añádela a `RUTAS_DE_IA` y a la lista fijada en `webapp/test/ia/puerta.test.ts`. **Comprueba antes** que `receipt.voice` funciona por la web sin una nota de voz previa: en el gateway lleva `notePairing: "consume"` (mira `gateway/src/web/aiGateway.ts`).
3. **El chat de Yala IA.** El caso `gasto_de_grupo` (`yala-ia/Formulario.tsx`, `yala-ia/intencion.ts`) abre hoy el formulario de gasto sin marcar a las personas nombradas. Tiene que dejarlas marcadas o usar la misma entrada de texto del punto 1.
4. **Crear el grupo con el asistente del iPhone** (`Yala/App/Views/Groups/AsistenteGrupo/`), con «Usar formulario» para quien lo prefiera. Es regla de Jürgen (30-dic-2026): donde el iPhone crea algo con un asistente, la web lleva el mismo.
   - Molde en la web: `webapp/src/client/app/presupuestos/Asistente.tsx` y sus textos comunes, `tPres.asistente`.
   - Seis pasos: nombre, ícono, reparto, deudas, moneda y resumen. Ideas del primer paso: viaje (`airplane`, `#0EA5E9`), casa (`house.fill`, `#F59E0B`), pareja (`heart.fill`, `#EC4899`), amigos (`person.3.fill`, `#6366F1`) y trabajo (`briefcase.fill`, `#475569`). Íconos extra: `fork.knife` `#F97316`, `car.fill` `#22C55E`, `gift.fill` `#D946EF`. «Menos pagos» viene encendido.
   - Crea con `/api/grupos/nuevo` y aplica reparto, `menosPagos` y `unaSolaMoneda` con `/api/grupos/ajustes`. Si los ajustes fallan, el grupo queda creado y se avisa. Pide «tu nombre» si no se conoce.
   - `NuevoGrupoHoja` queda como el formulario. También la usan `BandejaCompartir.tsx` y `yala-ia/Formulario.tsx`.
5. **Textos** en español neutro latinoamericano y en los 16 idiomas, en `webapp/src/client/i18n/areas/grupos-ayuda.ts` (`export const TEXTOS`, o falla `test/idiomas.test.ts`). Reutiliza los del iPhone: `asistenteGrupo.*` (`AsistenteGrupo.strings`), `gruposCaptura.chat.{greeting,placeholder,reply,adjust}` (`Localizable.strings`) y el aviso de `L10n.ReceiptSplit.failureNoLinesTextMessage`. Son nuevos: «Apuntar con Yala IA», «Escribirlo» y el ejemplo «Pagué 60 del taxi con Ana y Bruno».
6. **Permiso de Yala IA:** la web lo pide antes de usarla, con el mismo permiso guardado en la cuenta (`usePermiso("captura")`). Es decisión aprobada por Jürgen.
7. **Diseño.** Usa Mobbin como referencia para diseñar el asistente de creación del grupo y menciónalo en el PR. Antes de diseñar, mira `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas). Mobbin no tenía sesión iniciada en la Mini el 30-dic; si sigue así, dilo en el cierre y usa esa carpeta de referencias.
8. **Entrega.** Al terminar, pasa el ticket a `tickets/done/` con su resolución. Un PR a `2.4` con `Part of YAL-936`, en auto-merge. Los commits y el PR van sin firma de IA (sin `Co-Authored-By` ni «Generated with»). Capturas de antes y después en `capturas/`.

## Herramientas y permisos

- Si lo necesitas, tienes permiso explícito para usar un segundo simulador en la Max (además del de otra sesión) o el iPhone 14 de QA conectado por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, revisa `xcrun simctl list devices booted`. Al terminar, apaga y limpia solo los que tú encendiste. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador; no reintentes en bucle.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Herramienta ya montada

El arnés de capturas de la web está en la Mini, `~/Claude/entregas/Yala--paridad3-personas-grupos/arnes/`: `bash correr.sh <plan.py> <prefijo> <carpeta del build> "$PWD" [ancho]`, desde la raíz del worktree. Trae grupos sembrados y una Yala IA de mentira que contesta el ejemplo del taxi. Para avisos que duran poco, captura con alto fijo y no con `completa=True`: la captura completa remonta la pantalla.

## Qué NO hay que tocar

- Nada de la app iOS: ya hace todo esto.
- No rehagas lo que ya cerró la sesión de Personas y grupos.
- No despliegues ni apliques SQL. No debería hacer falta SQL nuevo.
- Los PR 1798, 1803 y 1804 tocan pantallas vecinas: lo nuevo, en archivos nuevos.

## Cómo se sabe que está bien

- «Pagué 60 del taxi con Ana y Bruno», escrito o dictado desde el grupo, deja el gasto listo entre los tres, a 20 cada uno, y se guarda con un toque.
- Un nombre que no está en el grupo se señala y no se reparte a ciegas.
- Sin permiso de Yala IA, se pide; sin cupo o sin Pro, se dice como en el resto de la web.
- El asistente crea el mismo grupo que el del iPhone con las mismas respuestas.
- Pruebas en `webapp/test/paridad3-grupos-ayuda/`, y `npm test`, `npm run typecheck` y `npm run build` en verde.

## Cierre

Deja el PR en auto-merge con el CI en marcha, sin esperar el merge, y cuando el trabajo esté completo cierra con `/cerrar-total`. Si una decisión impide seguir, márcala con `BLOQUEANTE:`. En modo nocturno, si queda una decisión vital pendiente, preserva el trabajo con un checkpoint recuperable y deja la card en «Espera decisión», sin `/cerrar-total` a ciegas. El cierre conserva «Saltado o asumido sin preguntar» y «Decidido sin consultar».

## Paso 0

Decisiones tomadas antes y durante la construcción (modo semi: todas son reversibles, ninguna vital).

1. **¿Funciona `receipt.voice` sin nota previa?** Sí. Sin una nota abierta, el gateway cuenta un uso normal (`gateway/src/rate_limiter.ts`), como el `readText` del iPhone. No hace falta tocar el gateway.
2. **Cuándo se salta la revisión.** Solo en un grupo, con lo escrito o dictado, y si todos los nombres casan, no hay propinas ni descuentos y las cuentas cuadran. La foto se revisa siempre.
3. **«Con Ana y Bruno» te incluye.** Si la lectura deja fuera a quien escribe «Pagué… con…», se le suma. «Entre Ana y Bruno» se queda en los dos.
4. **Moneda dicha.** «60 dólares» se guarda en dólares aunque el grupo aún no los use. Antes se quedaban como la moneda del grupo sin avisar.
5. **El chat marca a las personas en la página,** sin gastar otra consulta. Si alguien no está en el grupo, el formulario lo avisa y quedan marcados los que sí.
6. **«Usar formulario» conserva lo respondido** y enseña reparto, menos pagos y una sola moneda. El formulario de la Bandeja y del chat no cambia.
7. **Si fallan los ajustes,** el grupo ya existe: se dice, con «Reintentar» y «Ver el grupo». Reintentar no lo duplica.
8. **Fuera:** «Traer de Splitwise o Tricount» dentro del asistente (va en el PR 1844) y la captura escrita en Personas.

