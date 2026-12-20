Yala
# Propuesta de rediseño de división de boleta: selector, reparto e imagen compartida

---
escrito: 2026-12-20
cierre: cierra-sola
esfuerzo: medium
card: YAL-636
release: no
toca: docs/propuestas/2026-12-20-redisenio-division-boleta/, tickets/done/maquetas-redisenio-division-boleta.md
---

## Contexto

Jürgen usó por primera vez la división de boleta de Yala en una cena real de 13 personas (domingo 20-dic-2026) y notó varias cosas. Lo pidió así: «Nada más, lanza lo que dices», aprobando una sesión de propuesta con referencias de Mobbin para rediseñar tres cosas juntas y que él elija sobre maquetas antes de tocar código. Card: YAL-636.

Lo que notó Jürgen:
- Seleccionar las personas de una línea es complejo: cuando son muchas, es «clic, salir, entrar, clic y así 11 veces».
- En una línea la división se fuerza siempre igual; no permite que alguien pague más que otro (por ejemplo 60-30-10). Hace falta más flexibilidad.
- Sobre la imagen compartida preguntó: «interprétala como cualquiera de los usuarios, ¿te parece clara e intuitiva? ¿Qué cambiarías? Siento que hay cosas que se expresan mal».

Sus 2 capturas reales están en la Mini, en `~/Claude/referencias/propuesta-division-boleta-2026-12-20/`:
- `1-imagen-compartida-boleta.jpg`: la imagen compartida de la boleta (750x4160, muy larga). Mírala como la vería un amigo que la recibe por WhatsApp.
- `2-selector-personas-revisa-reparto.png`: la pantalla «Revisa el reparto» con el selector de personas de una línea.

Copia ambas capturas a `docs/propuestas/2026-12-20-redisenio-division-boleta/` para que queden junto a la propuesta y dentro del artifact.

Lectura previa de la imagen compartida (como la vería cualquiera de los amigos), para contrastarla con la tuya, no para copiarla sin revisar:
- Las cantidades al inicio de cada ítem marean: «12 Opción ilimitada de pollo (entre 12) S/ 99.00» o «4 Chicha milagrosa (entre 4) S/ 55.00» hacen pensar que esa persona pidió 12 pollos o 4 chichas, y no se ve cuánto costaba el ítem completo. Se leería mejor como «Opción ilimitada de pollo · 1/12 de S/ 1,188» o «tu parte: S/ 99.00», y con una línea corta por ítem en vez de un párrafo pegado con puntos donde los montos se parten de renglón.
- La parte de quien pagó queda escondida: arriba dice «A Jür le deben S/ 1,685.53», pero «La parte de Jür: S/ 212.47» aparece como línea suelta al fondo, sin decir qué consumió.
- La lista de ítems del final no tiene título («Detalle de la boleta») y parece pegada a «La parte de Jür». Con 13 personas la imagen sale larguísima y WhatsApp la comprime (ya se ve algo borrosa).
- Dos posibles bugs visuales: el monto de Raqs (`S/ 201.06`) sale más chico que el resto de montos, y abajo a la izquierda, debajo del logo de Yala, quedó una rayita fucsia suelta.
- Arriba solo dice «BOLETA», sin nombre del lugar ni título de la salida; y en la propina no queda claro si se dividió en partes iguales o proporcional al consumo.

## Qué se pide

1. **Inspeccionar el código actual (solo lectura).** Ubica en el repo la implementación de la pantalla «Revisa el reparto» (incluido el selector de personas por línea y cómo se reparte hoy cada línea) y el renderizador de la imagen compartida de boleta. Describe cómo funcionan hoy y por qué el selector obliga a repetir abrir-tocar-cerrar por cada persona. Identifica la causa de los dos bugs visuales de la captura: el tamaño de fuente reducido en el monto de Raqs (`S/ 201.06`) y la rayita fucsia suelta debajo del logo de Yala. No modifiques código Swift.

2. **Consultar Mobbin (referencia obligatoria de UI/UX).** Busca referencias de apps de división de cuentas, de selección múltiple en grupos grandes y de tarjetas o resúmenes compartibles. Cita en el artifact las referencias usadas (app, pantalla y qué se toma de cada una). Si Chrome en la máquina pide iniciar sesión en Mobbin, avisa por `preguntar-bot` para recibir referencias desde el conector de Mobbin; no te saltes Mobbin.

3. **Diseñar propuestas concretas**, con opciones A/B/C y una recomendada por decisión, en tres frentes:
   1. **Selector múltiple de personas por línea:** reemplazar el menú nativo que se cierra en cada toque (hoy exige 11 ciclos de abrir-tocar-cerrar para 11 personas) por un flujo rápido para grupos grandes: casillas de selección múltiple, atajos «Todos / Ninguno» o «Todos menos…», y acceso directo al tipo de reparto de esa línea.
   2. **Reparto flexible dentro de una misma línea:** permitir dividir una línea no solo en partes iguales, sino también por porcentaje (ej. 60-30-10), por monto exacto o por partes/porciones, con validación clara (que la suma cuadre con el total de la línea, redondeo de céntimos y qué pasa si falta asignar algo).
   3. **Rediseño de la imagen compartida de boleta:** corregir cómo se expresan cantidades y totales (evitar «12 Opción ilimitada de pollo (entre 12) S/ 99.00», que confunde); mejorar la legibilidad por ítem (evitar párrafos pegados con puntos); hacer visible la parte y el detalle de quien pagó la cuenta en vez de esconder «La parte de Jür» al fondo; titular claramente el detalle de la boleta; cuidar el largo y la compresión para WhatsApp en grupos de 10 a 15 personas; mostrar contexto del lugar o título de la salida en vez de solo «BOLETA»; aclarar la regla de propina (igual o proporcional); y corregir los dos bugs visuales detectados.

## Entregable

- Un **artifact visual interactivo** (HTML autocontenido) que siga `BRAND-VOICE.md` y el sistema visual de Yala, con:
  - maquetas fieles e interactivas de los tres frentes (con un caso de grupo grande, como la cena de 13 personas);
  - selector de decisiones A/B/C por frente, marcando la opción recomendada;
  - las 2 capturas de referencia de Jürgen al lado del estado actual;
  - la causa encontrada de los dos bugs visuales;
  - un plan de piezas chicas de implementación, acotadas por escenario, para encolar cuando Jürgen elija.
- Guarda la propuesta y el artifact en `docs/propuestas/2026-12-20-redisenio-division-boleta/` y deja el ticket de maquetas en `tickets/done/maquetas-redisenio-division-boleta.md`.
- El enlace del artifact debe quedar en el resumen de cierre para que llegue a Jürgen.

## Qué NO hay que tocar

- NO modificar código Swift, ni backend, ni el Gateway; no desplegar nada. Esta sesión es solo propuesta y maquetas.
- No cambiar `BRAND-VOICE.md` ni el sistema visual; úsalos como guía.
- No tocar archivos de otras sesiones vivas (hay trabajo de Live Activities en curso).

## Cómo se sabe que está bien

- Jürgen puede abrir el artifact, ver el estado actual con sus capturas, comparar opciones A/B/C de cada frente con la recomendada marcada y elegir sin leer código.
- Los tres frentes están cubiertos y los dos bugs visuales tienen causa identificada.
- Hay un plan de piezas chicas listo para implementar lo que elija.

## Cierre y reglas

- Si necesitas ver la app en simulador para capturar el estado actual, tienes permiso para usar un segundo simulador / iPhone 14 QA (tope: 2 en la Max, 1 en la Mini), respetando el pipeline serial de Yala: limpiar, build con `xcodebuild -jobs 2` sin simulador booteado, arrancar 1 simulador, capturar y apagar. Borra al cerrar el DerivedData de tu worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar. Apaga y limpia los simuladores que uses.
- Termina con `/cerrar-total`, con commits y PR sin firma de IA.
- Deja el PR en auto-merge sin esperar al CI ni a otros PRs; haz un único rebase sobre origin/2.4 si la base se movió.

## Paso 0 — decisiones (resueltas en semi, sin consultar: todas menores y reversibles)

1. **Formato del artifact:** HTML propio en `docs/propuestas/2026-12-20-redisenio-division-boleta/index.html` + `img/`, publicado desde ficheros (como las propuestas 2.4 anteriores), no con el tipo «Design»: el encargo pide el HTML en el repo.
2. **Cómo elige Jürgen:** selector A/B/C por frente guardado en su navegador y botón «Copiar mis elecciones». Sin base de datos del artifact: tres elecciones no la justifican.
3. **Recomendadas:** frente 1 B (hoja de la línea con casillas), frente 2 B (iguales/porciones/%/monto con «Falta asignar»), frente 3 B (una fila por persona + detalle una vez).
4. **Sin simulador:** el estado actual ya está en las capturas de Jürgen; la causa del monto encogido se mide con una reproducción SwiftUI en macOS, no compilando la app. Presupuesto de pruebas de interfaz: no aplica.
5. **Alcance de Grupos:** el cálculo por línea es compartido con «Dividir con IA» de Grupos; no se decide aquí, queda como pregunta dentro de la pieza del cálculo.
6. **Ticket:** `tickets/done/maquetas-redisenio-division-boleta.md`; las piezas de implementación no se crean como tickets hasta que Jürgen elija.
