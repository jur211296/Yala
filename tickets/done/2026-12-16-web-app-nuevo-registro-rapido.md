---
id: 2026-12-16-web-app-nuevo-registro-rapido
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-17-web-app-nuevo-registro-rapido (lote 18 de 23 de la auditoría de Yala web contra la app, YAL-545)
---
# Yala web: Nuevo registro más rápido, con divisa y sugerencias

Lote 18 de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. Apuntar desde la web obligaba a empezar de cero
cada vez y no dejaba elegir la divisa.

## Qué se pide

- Hoy, Ayer y Anteayer a un toque.
- Elegir la divisa (54) aunque la cuenta tenga otra.
- Descripciones sugeridas de tus registros, con su categoría y su cuenta.
- Sumar y restar en el monto («12+8,50»).
- Selector de categoría con buscador, íconos y colores.
- «Enviar y registrar otro» y atajo de teclado N.
- Arreglo: un borrador con cuenta archivada la conserva y la enseña; el cupo de 30 al día cuenta con el día de la persona.

## Paso 0

En el encargo (`encargos/lanzados/2026-12-17-web-app-nuevo-registro-rapido.md`), sección «Paso 0», copiado en el PR.

## Qué se hizo

- **Días a un toque** (`Apuntar.tsx`): cápsulas Hoy, Ayer y Anteayer, y el calendario al lado para otro día. Los días
  salen del calendario del navegador con `setDate` (no se saltan el cambio de mes ni de hora).
- **Divisa**: el símbolo junto al monto es un selector con las 54 divisas de la app (`STATIC_RATES_PER_USD` del núcleo),
  con su nombre en el idioma de la página. Sigue a la cuenta hasta que la persona la cambia a mano.
- **Descripciones que ya usaste** (`apuntar/sugerencias.ts`): port de `DescriptionSuggestionLogic.swift`, con los mismos
  casos que `DescriptionSuggestionLogicTests.swift`. Lee `/api/registros?nota=…&limite=200` (sin ruta nueva). Elegir una
  rellena también la categoría y la cuenta de su registro más reciente, si siguen visibles.
- **Cuentas en el monto** (`importe.ts`, `evaluarImporte` e `importeDeLaCuenta`): `+` y `-`, con «= resultado» debajo.
  Grupos y Saldar siguen con `importeValido`.
- **Selector de categoría** (`apuntar/SelectorCategoria.tsx`): panel dentro de la hoja con buscador (categoría o
  subcategoría, sin tildes), íconos y colores; flechas, Intro y Esc (que cierra el panel, no la hoja).
- **Enviar y registrar otro** (también ⌘/Ctrl+Intro): envía y deja la hoja con el mismo tipo, día, cuenta y divisa.
  **N** abre «Nuevo registro» desde cualquier sección (`Shell.tsx`), sin hoja abierta ni foco en un campo.
- **Cuenta archivada**: al editar un borrador, su cuenta sale como «· Archivada» y se conserva.
- **Cupo diario** (`app.ts`, `drafts.ts`): el día se cuenta en la zona que subió el iPhone (o la de por defecto del
  Worker). Antes, en Lima, se reiniciaba a las 7 p. m.
- Textos en los 16 idiomas en `i18n/areas/apuntar.ts`, con las claves de la app.

## Pruebas

- `webapp/test/apuntar.test.ts` (24): cálculo del monto, sugerencias (casos de la app), selector, días, divisas, cupo
  en Lima (30 entran, el 31 no, a las 7:30 p. m. sigue sin entrar, a las 12:01 a. m. sí), en Madrid y sin zona, y la
  forma del borrador (sin campos nuevos). Las cuatro del cupo fallan con el día de UTC.
- `npm run typecheck`, `npm test` (1039) y `npx vite build`, en verde.
- Recorrido con teclado en la maqueta: N, monto, Tab a Categoría, buscar y elegir, Esc, ⌘/Ctrl+Intro, Intro.

## Fuera

- La maqueta de capturas (`docs/web-app/parecida-a-la-app/herramientas/servidor-maqueta.mjs`) ya no sirve el Panel ni
  la Bandeja actuales (`neto`, `tipo` sin definir): falla igual en `2.4`. Las capturas se sacaron desde Cuentas.
