---
id: 2026-12-05-web-vocabulario-de-la-app
status: done
priority: medium
area: "web, legal"
created: 2026-12-05
updated: 2026-12-05
card: tablero-web-con-el-vocabulario-de-la-app-seo-dat-jj05
source: "encargo web-vocabulario-de-la-app (autorizado por Jürgen el 5-dic-2026, incluida política y términos)"
---

# La web habla como la app: «tu cuenta de Yala» y «Tú le das a Guardar»

El pulido de la web de diciembre pasó el contenido a «tu cuenta de Yala», pero dejó fuera tres sitios y los
textos legales. Ahora todos usan el vocabulario de la app.

## Hecho

- **Páginas de funciones** (`Web/src/content/seo.ts`, es y en): «confirmas / confirm» → «le das a Guardar / tap
  Save» en capturas y en voz/foto; «listo para confirmar» → «listo para guardar».
- **Datos estructurados** (`Web/src/layouts/Layout.astro`, es y en): «gratis, con cuenta en la nube» → «gratis,
  con tu cuenta de Yala»; «free, with a cloud account» → «free, with a Yala account».
- **`Web/public/llms.txt`** (solo español): las cinco menciones de «cuenta en la nube» → «cuenta de Yala».
- **Política y términos, 11 idiomas** (el texto vive en `Web/src/i18n/translations.ts`, claves `privacy*` y
  `terms*`; las páginas `.astro` solo lo pintan): solo el nombre de la cuenta, 198 líneas.
  es «cuenta de Yala» · en «Yala account» · de «Yala-Konto» · fr «compte Yala» · it «account Yala» ·
  pt y pt-pt «conta do Yala» · nl «Yala-account» · pl «konto Yala» (con su declinación) · ja «Yala アカウント» ·
  zh-Hans «Yala 账户». Son los términos que ya usaban la web y la app («Ajustes → Tu cuenta de Yala»).
- No cambió qué datos se guardan, dónde, ni ningún derecho u obligación. «La nube» como lugar («qué sube a la
  nube», «tus datos en la nube», «el paso a la nube») se queda: no es el nombre de la cuenta.
- «Última actualización» ya decía diciembre de 2026 en todos los idiomas: no cambia.

## Verificado

- `astro build` verde. En las 22 páginas legales generadas no queda «cuenta en la nube» ni su equivalente (solo
  un comentario HTML interno, «4. Cloud account»).
- En japonés y chino, un diff carácter a carácter confirma que solo cambió el nombre y el espacio antes de «Yala».

## Fuera

- Claves de FAQ antiguas en `translations.ts` (`faq1A`, `faq3A`, `faq4A`, `v3Faq3A`, `v3Faq4A`, todos los idiomas)
  siguen diciendo «cuenta en la nube», pero ninguna página las usa.
- No se publica: queda en 2.3.1 sin pasar a 1.0.
