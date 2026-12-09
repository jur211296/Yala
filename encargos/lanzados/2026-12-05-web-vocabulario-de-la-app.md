Yala
# Web con el vocabulario de la app: SEO, datos estructurados, llms.txt, política y términos
---
esfuerzo: medium
cierre: cierra-sola
card: tablero-web-con-el-vocabulario-de-la-app-seo-dat-jj05
toca: Web/src/content/seo.ts, Web/src/layouts/Layout.astro, Web/public/llms.txt, Web/src/pages/privacy.astro, Web/src/pages/terms.astro, Web/src/pages/de/privacy.astro, Web/src/pages/de/terms.astro, Web/src/pages/en/privacy.astro, Web/src/pages/en/terms.astro, Web/src/pages/fr/privacy.astro, Web/src/pages/fr/terms.astro, Web/src/pages/it/privacy.astro, Web/src/pages/it/terms.astro, Web/src/pages/ja/privacy.astro, Web/src/pages/ja/terms.astro, Web/src/pages/nl/privacy.astro, Web/src/pages/nl/terms.astro, Web/src/pages/pl/privacy.astro, Web/src/pages/pl/terms.astro, Web/src/pages/pt/privacy.astro, Web/src/pages/pt/terms.astro, Web/src/pages/pt-pt/privacy.astro, Web/src/pages/pt-pt/terms.astro, Web/src/pages/zh-Hans/privacy.astro, Web/src/pages/zh-Hans/terms.astro, tickets/backlog/2026-12-05-web-vocabulario-de-la-app.md, tickets/done/2026-12-05-web-vocabulario-de-la-app.md, encargos/lanzados/2026-12-05-web-vocabulario-de-la-app.md
---

Autorizado por Jürgen (5-dic 06:17 Lima, t2268u), **incluida la política y los términos**.

Jürgen decidió que en la web manda el vocabulario de la app. El pulido de la web (PR #1331) ya pasó el contenido a «tu cuenta de Yala» y «Tú le das a Guardar», pero dejó fuera de su `toca:` tres sitios que aún dicen «cuenta en la nube» o «Tú confirmas»: `Web/src/content/seo.ts`, los datos estructurados de `Layout.astro` y `public/llms.txt`. Y la política y los términos dicen «cuenta en la nube».

1. Alinea esos tres sitios en todos los idiomas que tengan.
2. En la política y los términos (todas las páginas de idioma), cambia **solo el nombre**: «cuenta en la nube» → «tu cuenta de Yala» (y su equivalente en cada idioma, igual que en #1331). No cambies qué datos se guardan, dónde, ni ningún derecho u obligación; si una frase pediría cambiar el sentido para que suene natural, no la toques y anótala. Si hay fecha de «última actualización», actualízala.
3. La política de la Bandeja con IA (PR #1300) puede estar tocando esas mismas páginas: parte de la 2.3.1 al día y, si choca, avisa con `BLOQUEANTE:`.
4. No se publica: queda en 2.3.1 sin pasar a 1.0.

**Reglas comunes.**
- Commits y PR sin firma de IA. No cambies la versión ni subas a TestFlight. No despliegues nada (los despliegues los hace Dan).
- iPhone 14: tiene TestFlight 2.3.1 con la cuenta REAL de Jürgen. Ahí no se modifica ningún dato suyo; si creas datos de prueba, márcalos `PRUEBA-` y bórralos todos antes de cerrar; nunca tocas Compartido ni cierras sesión ni reinstalas esa app. En Yala Dev no inicias sesión con su cuenta. Su teléfono personal no se usa.
- Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por DeviceMCP; si está ocupado, sigue con otra cosa. Apaga y borra los simuladores que usaste.
- Si un cambio se ve, guarda `capturas/antes.png` y `capturas/despues.png` en el worktree y lístalas en el cierre.
- Cierra con el PR en auto-merge, sin esperar el CI ni el merge; si queda rojo, lo recoge el destrabe nocturno.
- El informe de cierre va como artifact visual de Claude.

## Paso 0 — decisiones (resueltas en semi, sin pregunta vital)

1. **Dónde vive el texto legal.** Las páginas `privacy.astro`/`terms.astro` del `toca:` solo pintan; el texto está en `Web/src/i18n/translations.ts` (claves `privacy*`/`terms*`). → Se edita ahí. Ningún PR abierto toca `Web/`, y el PR de la política de la Bandeja con IA ya está mergeado en 2.3.1: no hay choque.
2. **Qué se cambia en lo legal.** Solo el nombre «cuenta en la nube» y sus equivalentes, conservando el artículo («la/tu»). «La nube» como lugar («qué sube a la nube», «tus datos en la nube») se queda: no es el nombre.
3. **Término por idioma.** El que ya usa la web: es «cuenta de Yala», en «Yala account», de «Yala-Konto», fr «compte Yala», it «account Yala», pt/pt-pt «conta do Yala», nl «Yala-account», pl «konto Yala», ja «Yala アカウント», zh «Yala 账户».
4. **«Tú confirmas».** → «Tú le das a Guardar» / «You tap Save», como en el pulido de la web; «Siempre confirmas tú: nada se guarda sin que lo revises» → «Nada se guarda hasta que lo revisas y le das a Guardar» (evita «Guardar… se guarda» y mantiene el sentido).
5. **Fecha.** Ya dice diciembre de 2026 en los once idiomas: no cambia.
6. **Claves FAQ viejas de `translations.ts`** con «cuenta en la nube»: ninguna página las usa → fuera, anotadas.
7. **Entrega.** Diff solo de `Web/`, `tickets/` y `encargos/`: no hay nada que compilar en Xcode; gate = build de la web + validación del índice. PR contra 2.3.1 en auto-merge, sin pasar a 1.0.
