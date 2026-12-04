---
name: la-build-espera-su-contenido
description: Subida a TestFlight con PRs que la deben llevar: si el plazo vence por la cola del CI (no por un rojo), se espera el contenido; en nocturno, con tope propio y corte cuando entra lo que pide la tanda
metadata:
  type: feedback
  indice: raiz
  titulo: "La build espera su contenido"
---

**Si una build debe llevar un PR y ese PR solo está atascado en la cola del CI, se espera a que entre; no se corta por el plazo del encargo ni se sube sin él.**

**Why:** 2026-11-19, build 5 de 2.3. El PR del contraste del modo claro tardó 3 h en cola (sin rojo). El encargo decía «30 min y BLOQUEANTE»; el bot, en nombre de Jürgen, eligió seguir esperando con la sesión viva (tope 18:30 Lima, revisión cada 10 min) porque él pidió la build CON el contraste.

**How to apply:** pasado el plazo, distingue cola de fallo (`gh run list --status queued`). Si es cola, pregunta con la opción «esperar» como recomendada y adelanta lo que no depende del CI: subir el número de build, archivar, dSYM y gate. Sube solo con el CI de la base en verde. Relacionado: [[upload-ok-no-es-build-aceptado]].

**Nocturno (2026-12-01, build 14):** sin nadie a quien preguntar, tomé «esperar» por defecto pasado el plazo de 60 min
(era cola, no rojo) con un tope propio de 05:00 Lima para que la build llegara antes de las 6. El CI de GitHub corría un
job de macOS a la vez: cada PR tardó ~1 h y cada merge volvía a hacer chocar en índices a los demás. Corté al entrar los
dos lotes que pedía la tanda del día y dejé fuera el tercero. Mide la cola con `gh run view <id> --json jobs` antes de
estimar, y corta cuando lo que pide la tanda ya está dentro.
