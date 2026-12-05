---
id: 2026-12-04-pulido-web-textos-y-capturas
status: done
priority: low
area: "web, dev-seed"
created: 2026-12-04
updated: 2026-12-04
card: tablero-pulido-de-la-web-y-las-capturas-textos-s-uxj1
source: "encargo 2026-12-04-pulido-web-textos-y-capturas (hallazgos del rediseño de la web)"
---

# Pulido de la web rediseñada y de los datos de ejemplo de sus capturas

Cuatro hallazgos del rediseño de yala-app.pe (mergeado en `2.3.1`, sin publicar) y dos decisiones de Jürgen del 4-dic:
en la web manda el vocabulario de la app y la guía del «anuncio dentro de la app» es la del aviso del banco.

## Lo medido (build de la web de `2.3.1`, 58 páginas)

| Hallazgo | ¿Visible? | Qué se hizo |
|---|---|---|
| Insignias «Respuesta rápida» / «Soporte personalizado» | No: solo en `translations.ts` (`supportTrustBadge1-2`) | Claves borradas en los 10 idiomas |
| Privacidad de la portada que solo nombra el archivo | No: la portada nueva ya nombra banco, correo, Apple Pay, el aviso y Tu IA; la frase vieja solo vivía en `v3Priv2` | Bloque `v3Priv*` borrado (5 claves × 10 idiomas) |
| Promesas Pro («Reportes avanzados», «Acceso adelantado», «soporte prioritario») | No | `pricingPro4-6`, `supportTopic4Text`, `v3ProDesc` y `faq7A` borradas; ticket de promesas Pro a `done/` |
| Datos de ejemplo de las capturas | Sí, en la app (semilla `realista`) | Arreglado en la semilla (abajo) |

Ninguna clave borrada se usa fuera de `translations.ts` (`grep` por clave en todo `Web/`); `/invite`, la única ruta de
servidor que importa ese archivo, no las lee.

## Vocabulario (español e inglés, los dos idiomas con esos textos)

«tu cuenta en la nube» → «tu cuenta de Yala» y «Tú confirmas» → «Tú le das a Guardar» (en: «Yala account», «You tap
Save») en `home.ts`, `help.ts`, `guides.ts` y `featuresNew.ts`, como la app («Pasar a tu cuenta de Yala», botón
«Guardar» de la Bandeja). La guía del aviso del banco ya estaba bien nombrada. Lo legal no se tocó.

## Semilla de desarrollo

- Los dos borradores de la Bandeja llevan la subcategoría de su comercio: «Almuerzo equipo» en Restaurantes y
  «Taxi aeropuerto» en Taxis y apps (antes, la primera por nombre: «Accesorios y juguetes»).
- El presupuesto de mascota de `realista` se llama como la categoría de la app («Mascotas y animales») y no «Maia 🐶».
- «Cuenta Principal» no queda en negativo (ver la prueba).
- Prueba: `YalaTests/PulidoWebCapturas231/SemillaDeCapturasTests.swift`. Prueba existente tocada solo en el dato:
  `DevSeedFichaTests.budgets_withoutPublicMaterial_keepTheRealistaNames`.

## Fuera, anotado

`Web/src/content/seo.ts` (dos «Tú confirmas» de páginas de funciones), `Web/src/layouts/Layout.astro` (datos
estructurados) y `Web/public/llms.txt` siguen diciendo «cuenta en la nube» / «Tú confirmas»: fuera del alcance del
encargo. La política de privacidad y los términos dicen «cuenta en la nube»: es otro nombre de lo mismo, no una
contradicción; queda para Jürgen si quiere alinearlos.
