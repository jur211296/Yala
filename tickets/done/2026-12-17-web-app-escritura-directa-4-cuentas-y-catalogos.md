---
id: 2026-12-17-web-app-escritura-directa-4-cuentas-y-catalogos
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-17
card: YAL-576
source: encargo 2026-12-17-web-app-escritura-directa-4-cuentas-y-catalogos (parte 4 de 9 de la escritura directa en Yala web)
---
# Yala web, escritura directa 4/9: cuentas, categorías, subcategorías y etiquetas

Desde la web se crean, editan y archivan cuentas, y se crean, editan, ocultan y ordenan categorías, subcategorías y
etiquetas, directo en la nube y sin el iPhone. Lo nuevo aparece en Apuntar y en Registros en cuanto vuelven a pedir sus
listas (Apuntar al abrirse, Registros al entrar).

## Qué quedó

- **Worker** (`webapp/src/worker/escrituraCatalogos.ts`, registrado en `rutasEscritura.ts`): `POST /api/cuentas/guardar`,
  `/api/cuentas/archivar`, `/api/categorias/guardar`, `/api/subcategorias/guardar` y `/api/etiquetas/guardar`, sobre
  `web_upsert_account`, `web_archive_account`, `web_upsert_category`, `web_upsert_subcategory` y `web_upsert_tag`. Y la
  lectura `GET /api/cuentas/editable` (`rutas.ts`), porque el formulario necesita los días y el límite de la tarjeta tal
  cual. Mandan solo lo que cambió. Reglas como la app: tipos `AccountType`, días de corte y pago 1-28, aviso 0/1/3/5 días,
  límite positivo o sin límite (solo la principal de la tarjeta), necesidad `SubcategoryNeed`. La moneda de una cuenta, el
  lado gasto/ingreso de una categoría y la categoría de una subcategoría solo se eligen al crear. Un nombre repetido (sin
  mirar mayúsculas, en su lista) se rechaza. Ordenar escribe `sort_order` solo en las que se mueven.
- **Página**: «Nueva cuenta» arriba de Cuentas; «Editar» y «Archivar» (segundo toque) en el detalle. En Ajustes ›
  Categorías y Etiquetas, «Nueva…», el lápiz de cada fila, «Nueva subcategoría» desde la hoja de una categoría y
  «Ordenar» con flechas (categorías y subcategorías dentro de la suya). Piezas compartidas en `formulario.tsx`/`.css`
  (selector de color y de ícono, interruptor). Diseño con referencias de Mobbin (Bonsai, Mercury, Square).
- **Textos**: nuevos en los 16 idiomas; fuera «Crear, editar y archivar cuentas se hace en tu iPhone», «Se crean y se
  editan en el iPhone» y el «Hazlo en tu iPhone» de la tarjeta sin día de corte.
- **Pruebas**: `webapp/test/escritura-personal/cuentas-catalogos.test.ts` (29) y la lista de rutas de `base.test.ts`.
  Recorrido en local con la nube falsa: crear tarjeta, editar, archivar, ordenar, crear subcategoría y nombre repetido.

## Pendiente fuera de este ticket

- Aplicar `webapp/supabase/web6_01_escritura_personal.sql` y desplegar el Worker (Dan). Hasta entonces todo guardado
  responde «Guardar desde la web todavía no está activado».
- **Saldo inicial** al crear una cuenta: web6_01 no deja escribir `balance_adjustment_type` desde la web. Card YAL-596.
- **Ordenar etiquetas**: la tabla `tags` no tiene columna de orden; la app las lista por nombre. No se hace.
- Ordenar son varias escrituras (una por fila movida): si una falla, la página lo dice y vuelve a leer.
