---
id: 2026-12-16-web-app-ajustes-cuentas-categorias-y-pro
status: done
priority: medium
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-17-web-app-ajustes-cuentas-categorias-y-pro (lote 17 de 23 de la auditoría de Yala web contra la app, YAL-544)
---
# Yala web: Ajustes con tu plan, tus categorías y la ayuda

Lote 17 de los 23 de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. Ajustes de la web no decía si la
cuenta es Pro, no enseñaba las categorías ni las etiquetas, no tenía ayuda ni enlaces legales, y «Más» en el celular
no seguía el orden de la app.

## Qué se pide

- Yala Pro: si la cuenta es Pro y hasta cuándo, de `account_entitlements` en la D1, en lectura.
- Categorías y subcategorías (activas y ocultas) y Etiquetas, en lectura, cada una con enlace a sus registros.
- Ayuda: preguntas frecuentes, contacto, novedades, privacidad y términos en el idioma de la persona.
- Exportar desde Ajustes, a Registros con la hoja de exportar.
- «Más» en el celular con el orden de la app.

## Paso 0

En el encargo (`encargos/lanzados/2026-12-17-web-app-ajustes-cuentas-categorias-y-pro.md`), sección «Paso 0 —
decisiones» (D0 a D9).

## Qué se hizo

- **Plan** (`webapp/src/worker/lecturas/plan.ts`, ruta `/api/ajustes/plan`): `SELECT` con nombre de producto y
  vencimiento; Pro mientras no venza, la regla de `isProActive` del gateway. Devuelve `{pro, tipo, hasta}` y nada de
  la compra. Vale también para una cuenta «solo Grupos».
- **Catálogos** (`lecturas/catalogos.ts`, ruta `/api/ajustes/catalogos`): categorías con sus subcategorías y las
  ocultas, por el `listar_categorias` del núcleo; etiquetas con color, ícono y si están activas. Sin permiso para esas
  columnas, relee con el nombre; si las etiquetas fallan, llegan como `null` y las categorías igual.
- **Pantalla** (`app/ajustes/Listas.tsx`, `ajustes.css`, `Configurar.tsx`): sección «Organización» arriba, como en la
  app (Yala Pro, Categorías y Etiquetas con su número, Exportar datos), y «¿Necesitas ayuda?» y «Legal» antes de
  salir. Categorías y Etiquetas abren una hoja en lectura con Activas y Ocultas (o Inactivas); cada fila lleva a sus
  registros de todo el tiempo. Carga, vacío y error con «Reintentar».
- **Más** (`Shell.tsx`): Panel y Registros arriba, Estadísticas, Planificación y «Más herramientas» (Bandeja, Grupos,
  Ajustes), como `VistaMasArmado` de la app 2.4.
- Textos en `webapp/src/client/i18n/areas/ajustes.ts`, 16 idiomas, de los `.lproj` de la app; tres son de la web
  («hasta el …» y las dos notas de que se gestiona en el iPhone).

## Cómo se comprobó

- `npm run typecheck`, `npm test` (1014, 13 nuevas en `test/ajustes.test.ts`) y `npx vite build`, en verde.
- Contra la D1 falsa con la migración real `0002_account_entitlements.sql`: vencida, sin fila y en el instante del
  vencimiento salen gratis; la respuesta no trae `original_transaction_id` ni `bound_via`.
- Los 25 enlaces de ayuda de los 16 idiomas, con curl: 24 dan 200; la App Store da 301 a la tienda del país de quien
  la abre, que da 200.
- Capturas del servidor de ejemplo en claro y oscuro a 390, 820 y 1280 px, más las hojas.

## Quedó fuera

- Reportes en «Más» (Comparativa y Flujo de caja): llegan con sus lotes.
- Si la suscripción se renueva sola: la D1 no lo guarda.
- Desplegar el Worker: es de Dan.
