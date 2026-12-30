---
id: 2026-12-29-paridad-cuentas-lista-y-orden-2
status: done
priority: low
area: "web, app, accounts"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift
  - webapp/src/client/app/CuentaDetalle.tsx
  - webapp/src/client/app/Cuentas.tsx
  - webapp/src/client/app/Panel.tsx
---
# Paridad app y web: Cuentas: tu orden y tu dinero (2 de 2)

**Qué gana la persona.** El orden, el ícono y qué cuentas suman en «Tu dinero hoy» valen en los dos lados.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-cuentas-lista-y-orden-2`: ahí está cada diferencia con su captura.

## Arreglos

### No se pueden sacar del archivo varias cuentas a la vez ni deshacerlo (CTA-37, baja)

- **En el iPhone:** «Seleccionar», «Seleccionar todo», «Desarchivar» y «Deshacer».
- **En la web:** Una por una, desde cada cuenta, sin deshacer.
- **Arreglo:** Añadir selección múltiple en Archivadas.
- **Código iPhone:** `Yala/App/Views/Settings/CuentasAjustes24/ArchivadasCuentas24View.swift:182`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:818`

### El período se elige en la web; en la app manda el del Panel (CTA-39, baja)

- **En el iPhone:** Usa el período elegido en el Panel, sin selector en la hoja.
- **En la web:** Tiene su propio selector y empieza en «Este mes».
- **Ejemplo, y prueba de cierre:** Con el Panel en «Este año», la app abre la cuenta con el año y la web con el mes.
- **Arreglo:** Llevar el selector a la hoja de la app.
- **Código iPhone:** `Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift:457`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:481`

### Filtrar el Panel por una cuenta solo existe en la app (CTA-41, baja)

- **En el iPhone:** «Filtrar por esta cuenta» deja el Panel solo con ella.
- **En la web:** No existe; lo más parecido es «Ver todos los registros».
- **Arreglo:** Que el Panel de la web acepte una cuenta como filtro.
- **Código iPhone:** `Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift:477`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:495`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-869)

- **CTA-37.** En Archivadas: «Seleccionar», «Seleccionar todo», «Desarchivar» y «Deshacer» durante seis segundos. Si no caben todas en el plan gratis, no sale ninguna.
- **CTA-39.** La hoja de la cuenta del iPhone tiene su selector de período, que no mueve el del Panel. En la web, una cuenta abierta desde el Panel abre en el período del Panel.
- **CTA-41.** «Filtrar por esta cuenta» deja el Panel de la web solo con ella.

Pruebas: `webapp/test/paridad3-cuentas/`. Capturas: `capturas/2026-12-30-paridad3-cuentas/`. Se ve cuando Dan despliegue la web.
