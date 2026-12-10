---
id: accounts-settings-list-redesign
status: done
priority: medium
area: "accounts, settings, ui"
created: 2026-10-03
updated: 2026-12-10
source: diseño aprobado por Jürgen el 2026-10-03 (lienzo «Cuentas del Panel — propuestas», página «Rediseño de cuentas», pantallas 4 y 6)
---

# Ajustes › Cuentas: lista clara, tocar abre la vista de la cuenta, y desarchivar en lote

## La idea

Segunda entrega del rediseño de cuentas (la primera es `panel-accounts-redesign`). Diseño aprobado: https://claude.ai/artifact/LvWp7bj43PJY1S2Rin9Cu3

- **Lista**, no carrusel: aquí se gestionan muchas cuentas. Cabecera con el total («5 activas · S/ X en total»).
- Cada fila: icono de color, **nombre** (siempre; hoy sale el número de cuenta en su lugar si lo hay,
  `AccountsSettingsListView.swift:293-296`), «tipo · moneda» y, si hay número, enmascarado (`••4821`), saldo a la derecha.
- **Tocar una cuenta abre la misma vista de cuenta del Panel** (`AccountDetailSheet`) y se edita desde ahí: un solo
  sitio para ver y editar. Hoy abre el formulario directo.
- Debajo, tres filas que se tocan: **Colecciones de cuentas** (ticket `account-collections`), **Cuentas del sistema**
  (las `Grupos [moneda]` que crea Grupos) y **Archivadas**.
- **Archivadas** abre su lista con **selección en lote** al estilo de la bandeja (`InboxView`: «Cancelar» /
  «Seleccionar todo» arriba, barra abajo con «N seleccionadas» y **Desarchivar**).

## Antes de empezar

- El subtítulo de Archivadas no puede decir «no suman al total» sin decidir `archived-accounts-still-count-in-the-panel-total`. Decidido el 2026-10-03: suma lo que no está excluido; archivar desde el formulario excluye, pero una archivada re-incluida (o archivada antes de ese día, o por el downgrade) suma. El subtítulo no puede afirmar «no suman» a secas.
- Reordenar se queda (botón de la toolbar, como hoy).

## Medido en 2.1 (triage 2026-10-08)

- La fila sigue enseñando el número de cuenta en lugar del nombre si lo hay (`Yala/App/Views/Settings/AccountsSettingsListView.swift:293-296`).
- Tocar sigue abriendo `AccountFormView` directo (`:104`, `:109`), no `AccountDetailSheet`. No hay filas de colecciones, del sistema ni de archivadas con lote. El fichero no ha cambiado desde el 03-oct.

Triage 2026-10-08: abierto · medium → medium · nada de la segunda entrega está hecho: la fila prioriza el número y tocar abre el formulario (AccountsSettingsListView.swift:293-296).

## Hecho en cuentas 2.4 (2026-12-10)

Construido con la decisión de Jürgen del 2026-12-09 (maquetas de cuentas 2.4, punto 5), PR «Cuentas 2.4: lista, formulario y widget»:

- Arriba, cuántas activas y el total en la divisa preferida (sin las excluidas, «≈» si una tasa no es exacta).
- Cada fila con icono y color, el NOMBRE (no el número), «tipo · moneda · ••4821» y el saldo; en otra divisa, el equivalente; una tarjeta de crédito, lo que se debe y «41 % del límite».
- Tocar una cuenta abre la cuenta (`AccountDetailSheet`, el análisis de hoy); el formulario, con «Editar». Las líneas de otra divisa abren su tarjeta.
- «Archivadas · N» abre su lista: «Seleccionar», marcar, «Desarchivar» y un aviso con «Deshacer». Con el plan gratis, si pasaría de 4 activas, lo dice antes y ofrece Pro; no desarchiva ninguna a medias. Tocar una archivada (sin seleccionar) abre su formulario: la hoja de cuenta no abre archivadas.
- Fuera: Colecciones de cuentas (sigue en `account-collections`). Las cuentas del sistema siguen en su bloque.
