Yala
# Grabar en video cuatro guías de la web: Apple Pay, aviso del banco, correo del banco y Conecta tu IA
---
esfuerzo: medium
cierre: cierra-sola
card: tablero-grabar-en-video-cuatro-guias-de-la-web-a-bz6x
toca: Web/public/guias/, Web/src/content/guides.ts, YalaUITests/Flows/TutorialVideoRecordingUITests.swift, tickets/backlog/2026-12-05-guias-web-en-video.md, tickets/done/2026-12-05-guias-web-en-video.md, encargos/lanzados/2026-12-05-guias-web-en-video.md
---

Autorizado por Jürgen (5-dic 06:17 Lima, t2268u).

Las guías de la web «Apple Pay», «aviso del banco», «correo del banco» y «Conecta tu IA» no tienen video. Las de «Dividir una boleta» y «La Bandeja» sí (`Web/public/guias/*-es-{light,dark}.{mp4,webm}`): copia ese molde (formato, duración, claro y oscuro, cómo se enlazan en `guides.ts`).

1. Graba cada guía en el **iPhone 14 por DeviceMCP con Yala Dev y la semilla**, nunca con la app de TestFlight ni con la cuenta real (si lo que muestra la guía no se puede sembrar, usa el simulador y anótalo). Si `TutorialVideoRecordingUITests` ayuda a guionar, úsalo; ojo que algunas pruebas buscan `budgets_create_fab`, un id que ya no existe: si te bloquea en este archivo, arréglalo.
2. Los videos muestran lo que hace hoy 2.3.1 y no prometen nada sin respaldo (la Bandeja con IA está apagada en producción: si la guía de Conecta tu IA depende de algo apagado, muéstralo tal cual o avisa con `BLOQUEANTE:`).
3. Enlázalos en `guides.ts` y revisa la web en local (claro y oscuro, móvil y escritorio).

**Reglas comunes.**
- Commits y PR sin firma de IA. No cambies la versión ni subas a TestFlight. No despliegues nada (los despliegues los hace Dan).
- iPhone 14: tiene TestFlight 2.3.1 con la cuenta REAL de Jürgen. Ahí no se modifica ningún dato suyo; si creas datos de prueba, márcalos `PRUEBA-` y bórralos todos antes de cerrar; nunca tocas Compartido ni cierras sesión ni reinstalas esa app. En Yala Dev no inicias sesión con su cuenta. Su teléfono personal no se usa.
- Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por DeviceMCP; si está ocupado, sigue con otra cosa. Apaga y borra los simuladores que usaste.
- Si un cambio se ve, guarda `capturas/antes.png` y `capturas/despues.png` en el worktree y lístalas en el cierre.
- Cierra con el PR en auto-merge, sin esperar el CI ni el merge; si queda rojo, lo recoge el destrabe nocturno.
- El informe de cierre va como artifact visual de Claude.

## Paso 0 — decisiones (resueltas en semiautónomo por Frank, 5-dic)

1. **Dónde se graba: simulador iPhone 17 Pro de la Max, no el iPhone 14.** El iPhone 14 estaba tomado por la sesión de tirones de la Mini (candado del dispositivo). El molde (Bandeja y Boleta) se grabó en ese simulador, que además da claro y oscuro por argumento y barra de estado limpia. Lo anoto en el cierre.
2. **Qué app: el esquema «Yala» compilado en Debug, con las semillas `-uitest-*`, no Yala Dev.** Yala Dev enseña en «Tu IA» la dirección de staging del conector y en Ajustes filas de desarrollo. La Debug de «Yala» acepta las mismas semillas, muestra `mcp.yala-app.pe` y en Atajos sale como «Yala». Sin TestFlight ni cuenta real: el simulador no tiene iCloud.
3. **Los pasos que pasan en Atajos, Gmail o Claude se muestran con la guía propia de la app** (Tutoriales › Registrar con Apple Pay, Avisos del banco › BCP, Correo del banco › Gmail, Tu IA). Motivo: en iOS 27 Atajos ya no se ve como dicen los pasos (la automatización vive dentro de «Nuevo atajo» y la variable de Wallet es «Transacción»), y en el simulador no se puede comprobar que un pago o una notificación disparen la automatización. Grabar Atajos sin poder verificarlo prometería algo sin respaldo. Hallazgo aparte, con su ticket.
4. **Un clip por paso de la web**, con el número de pasos que ya tiene `guides.ts` (6, 6, 6 y 5): la pastilla «n/total» del video coincide con la lista de la página. El texto de los pasos no se toca.
5. **Último paso de cada guía:** Apple Pay y Correo del banco acaban en la Bandeja con el borrador sembrado de Starbucks (llegado por Apple Pay y por el correo, unidos). Aviso del banco acaba en «Ya lo configuré»: no hay semilla de borrador de aviso y no se inventa. Conecta tu IA acaba en la Bandeja, pestaña «De tu IA».
6. **Correo del banco usa la variante con código de Gmail** (`-uitest-bank-email-gmail-code`), que es la que describe el paso 4 de la web. La app también sabe del enlace sin código; se anota en «Encontrado».
7. **Una ruta fuera del `toca:`:** los clips por paso y los guiones van en `docs/web-renovacion-2026-12/video-fuente/` (`captura/` y `guias/<source>/`), como el molde. Nadie más la tiene en su toca.
8. **`TutorialVideoRecordingUITests` no se usa ni se toca:** no hizo falta para guionar (se conduce con `axe`, como el molde).
